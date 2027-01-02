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
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Conjuring as Conjuring
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Forbidding as Forbidding
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.PlayerCondition as PlayerCondition
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopiedFrom as CopiedFrom
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FlashPermission as FlashPermission
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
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
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayedAs as PlayedAs
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.WithCounters as WithCounters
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
  let make (c, (k, value)) = AlternativeCost.MkAlternativeCost {AlternativeCost.condition = c, AlternativeCost.cost = k, AlternativeCost.payingManaValue = value, AlternativeCost.spendOnly = Nothing}
      match a = Just (AlternativeCost.condition a, (AlternativeCost.cost a, AlternativeCost.payingManaValue a))
      nothing = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []}
      said =
        Grammar.choice
          [ stated (Grammar.before "you may " (Grammar.after (Grammar.choice [paid, matched]) (" rather than pay " <> Reference.self <> "'s mana cost"))),
            stated (Grammar.exactly ("you may cast " <> Reference.self <> " without paying its mana cost") nothing),
            Grammar.exactly ("you may pay {X} rather than pay " <> Reference.self <> "'s mana cost, where X is its mana value") (nothing, Just ManaValuePayment.GenericMana)
          ]
      stated = Grammar.partial (\k -> Just (k, Nothing)) (\(k, value) -> maybe (Just k) (const Nothing) value)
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
  let verbs = fmap (Bifunctor.bimap Text.pack Text.pack) [("paying ", "pay "), ("discarding ", "discard "), ("sacrificing ", "sacrifice "), ("exiling ", "exile "), ("tapping ", "tap "), ("returning ", "return "), ("removing ", "remove "), ("revealing ", "reveal "), ("foraging", "forage")]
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

-- | What is done, each part with its verb: "paying 3 life and discarding a card".
components :: Grammar [Component]
components = Grammar.listed "and" (gerund (Cost.lowered Cost.component))

by :: Grammar Manner
by =
  let also = Grammar.embed Also (\m -> case m of Also cs -> Just cs; _ -> Nothing)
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
  let make (((zone, how), (gate, counters)), away) =
        CastingPermission.CastFrom
          (ZonePermission.plain zone)
            { ZonePermission.using = case how of Just (Left family) -> Just family; _ -> Nothing,
              ZonePermission.additionalCosts = case how of Just (Right (Also cs)) -> cs; Just (Right (Instead _ cs)) -> cs; _ -> [],
              ZonePermission.alternativeCost = case how of Just (Right (Instead k _)) -> Just (PermissionCost.InsteadOfManaCost k); _ -> Nothing,
              ZonePermission.condition = gate,
              ZonePermission.entersWith = counters,
              ZonePermission.exiledInstead = away
            }
      match p = case p of
        CastingPermission.CastFrom z ->
          let how = case (ZonePermission.using z, ZonePermission.alternativeCost z, ZonePermission.additionalCosts z) of
                (Just family, _, _) -> Just (Left family)
                (_, Just (PermissionCost.InsteadOfManaCost k), cs) -> Just (Right (Instead k cs))
                (_, _, cs@(_ : _)) -> Just (Right (Also cs))
                _ -> Nothing
           in Just (((ZonePermission.from z, how), (ZonePermission.condition z, ZonePermission.entersWith z)), ZonePermission.exiledInstead z)
        _ -> Nothing
      zones = Grammar.choice [Grammar.exactly "your graveyard" Zone.Graveyard, Grammar.exactly "exile" Zone.Exile]
      families = [("bestow", KeywordFamily.Bestow), ("blitz", KeywordFamily.Blitz), ("mutate", KeywordFamily.Mutate), ("warp", KeywordFamily.Warp)]
      using :: Grammar (Either KeywordFamily.KeywordFamily Manner)
      using = Grammar.embed Left (either Just (const Nothing)) (Grammar.before " using its " (Grammar.after (Grammar.spelled (fmap (Bifunctor.first Text.pack) families)) " ability"))
      manner = Grammar.choice [Grammar.exactly "" Nothing, just using, just (Grammar.embed Right (either (const Nothing) Just) by)]
      gated = Grammar.choice [Grammar.exactly "" Nothing, just (Grammar.before " as long as " Condition.casting), just (Grammar.before " if " Condition.casting)]
      laden = Grammar.partial (\r -> case r of EntryRewrite.WithCounters c -> Just c; _ -> Nothing) (Just . EntryRewrite.WithCounters) Static.laden
      countered = Grammar.choice (Grammar.exactly "" Nothing : fmap (\whole -> just (Grammar.before (". if you do, " <> whole <> " enters with ") laden)) ["it", Reference.self])
      gone = Grammar.choice (Grammar.exactly "" Nothing : fmap (\it -> Grammar.exactly (". if you cast " <> it <> " this way and it would be put into your graveyard, exile it instead") (Just PlayerRelation.You)) ["it", Reference.self])
   in Grammar.embed make match (Grammar.both (Grammar.before ("you may cast " <> Reference.self <> " from ") (Grammar.both (Grammar.both zones manner) (Grammar.both gated countered))) gone)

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
          gated (Grammar.before "as long as " (Grammar.after Condition.casting (", " <> granted))),
          Grammar.exactly (granted <> punished) (CastingPermission.CastAsThoughItHadFlash plain {FlashPermission.outsideSorceryTiming = Just penalty}),
          dearer (Grammar.before (granted <> " if you pay ") (Grammar.after Pricing.amount " more to cast it")),
          acting (Grammar.before (granted <> " if you ") (Grammar.after (Grammar.listed "and" (Cost.lowered Cost.component)) " as an additional cost to cast it")),
          acting (Grammar.before granted (costs by)),
          gated (Grammar.before (granted <> " if ") gating),
          gated (Grammar.before (granted <> " if it targets ") aimed),
          Grammar.exactly granted (CastingPermission.CastAsThoughItHadFlash plain)
        ]

-- | A permanent, of the one the spell targets or, an Aura spell, is to enchant (CR
-- 303.4a).
aimed :: Grammar Condition.Type.Condition
aimed =
  let slot s = SlotName.MkSlotName (Text.pack (if Set.member (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)) (Scope.kinds s) then "enchant" else "target"))
      asked s f = Comparing.compares (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Noun.conjunction (Filter.IsBound (slot s) : Noun.conjuncts f)))) Comparison.AtLeast 1
      unasked s c = case c of
        Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And (_ : fs) <- Count.Type.filter n, c == asked s (Noun.conjunction fs) -> Just (Noun.conjunction fs)
        _ -> Nothing
      permanent = Cost.articled Noun.Permanent
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens permanent,
          Grammar.parse = \s t -> fmap (\(f, after, rest) -> (asked s f, after, rest)) (Grammar.parse permanent s t),
          Grammar.render = \s c -> foldMap (Grammar.render permanent s) (unasked s c)
        }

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
      whole = Modal.MkModal {Modal.modes = Seq.singleton Mode.MkMode {Mode.clauses = Seq.singleton instructed, Mode.targetSlots = Map.empty}, Modal.selection = ModeSelection.ChooseExactly 1, Modal.memory = ModeMemory.NoMemory, Modal.listing = ModeListing.Bulleted, Modal.shared = Seq.empty}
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
      CastFromZone.asThoughYours = False,
      CastFromZone.spendOnly = Nothing,
      CastFromZone.intoCommanderGames = False
    }

-- | "Conjure a card of your choice from ~'s spellbook into your hand. You may cast
-- that card this turn without paying its mana cost": leave to cast it from there
-- for no mana (CR 118.9), which ends once it leaves (CR 400.7).
readied :: Grammar [Pile.Effect]
readied =
  let slot = SlotName.MkSlotName (Text.pack "conjured")
      leave =
        Effect.AffectPlayers
          AffectPlayers.MkAffectPlayers
            { AffectPlayers.duration = Duration.UntilEndOfTurn,
              AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You),
              AffectPlayers.effect = PlayerEffect.CastFrom (opened (InZone.MkInZone Zone.Hand Reference.you) (Filter.IsBound slot)) {CastFromZone.alternativeCost = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []))}
            }
      make what = case Conjuring.conjuring Reference.you False (what, ConjureDestination.Hand) of
        Effect.Conjure c -> [Effect.Conjure c {Conjure.slot = Just slot}, leave]
        e -> [e]
      match es = do
        e <- Maybe.listToMaybe es
        (what, _) <- Conjuring.conjured e
        Monad.guard (make what == es) *> Just what
      final = " into your hand. you may cast that card this turn without paying its mana cost"
   in Grammar.mentioning final . Reference.forgetting . Grammar.embed make match $
        Grammar.before "conjure " (Grammar.after (Grammar.choice [Conjuring.called, Conjuring.picked, Conjuring.spellbound]) final)

-- | Those of your zones from which a rule lets you play cards.
places :: Grammar InZone.InZone
places = Grammar.choice [Grammar.exactly " from the top of your library" (InZone.MkInZone Zone.Library Reference.you), Grammar.exactly " from your graveyard" (InZone.MkInZone Zone.Graveyard Reference.you), Grammar.exactly " from the top of any player's library" (InZone.MkInZone Zone.Library (PlayerRef.Relative PlayerRelation.AnyPlayer))]

-- | One rule alone.
casts :: Grammar CastFromZone.CastFromZone -> Grammar [PlayerEffect.PlayerEffect]
casts = Grammar.embed (pure . PlayerEffect.CastFrom) (\es -> case es of [PlayerEffect.CastFrom c] -> Just c; _ -> Nothing)

-- | What a sentence after says of the spells cast so.
data Ending
  = Plainly
  | -- | The permanent each becomes enters with counters (CR 614.1c).
    Laden WithCounters.WithCounters
  | -- | It enters tapped.
    Tapped
  | -- | It is exiled rather than put into the graveyard of whoever that is.
    Away PlayerRelation.PlayerRelation
  | -- | It is cast for that rather than its mana cost (CR 118.9).
    Priced PermissionCost.PermissionCost
  | -- | It costs so much less (CR 601.2f).
    Cheaper Integer
  | -- | No more than one is cast so each turn.
    Rationed
  deriving (Eq, Show)

-- | A rule with what is said of it in a sentence after.
ended :: Grammar Ending -> Grammar CastFromZone.CastFromZone -> Grammar CastFromZone.CastFromZone
ended endings g =
  let make (c, ending) = case ending of
        Plainly -> c
        Laden counters -> c {CastFromZone.entersWith = Just counters}
        Tapped -> c {CastFromZone.spellEnters = TapState.Tapped}
        Away whose -> c {CastFromZone.exiledInstead = Just whose}
        Priced price -> c {CastFromZone.alternativeCost = Just price}
        Cheaper n -> c {CastFromZone.reduction = Integer.toNaturalSaturating n}
        Rationed -> c {CastFromZone.limit = PermissionLimit.OnceEachTurn}
      match c
        | CastFromZone.reduction c > 0 = (c {CastFromZone.reduction = 0}, Cheaper (toInteger (CastFromZone.reduction c)))
        | CastFromZone.limit c == PermissionLimit.OnceEachTurn, CastFromZone.verb c == PermissionVerb.Cast, CastFromZone.pool c == PermissionPool.InExiledPile ExiledPile.OwnAbilities = (c {CastFromZone.limit = PermissionLimit.Unlimited}, Rationed)
        | Just counters <- CastFromZone.entersWith c = (c {CastFromZone.entersWith = Nothing}, Laden counters)
        | Just whose <- CastFromZone.exiledInstead c = (c {CastFromZone.exiledInstead = Nothing}, Away whose)
        | CastFromZone.spellEnters c == TapState.Tapped = (c {CastFromZone.spellEnters = TapState.Untapped}, Tapped)
        | Just price <- CastFromZone.alternativeCost c = (c {CastFromZone.alternativeCost = Nothing}, Priced price)
        | otherwise = (c, Plainly)
   in Grammar.embed make (Just . match) (Grammar.both g endings)

-- | A price said after, or none.
lived :: Grammar Ending
lived = Grammar.choice [Grammar.exactly "" Plainly, Grammar.embed Priced (\e -> case e of Priced price -> Just price; _ -> Nothing) Pile.inLife]

-- | "If you cast a spell this way, that creature enters with a finality counter
-- on it" (CR 614.1c).
entering :: Grammar Ending
entering = Grammar.choice (fmap (\kind -> Grammar.before (". if you cast a spell this way, that " <> kind <> " enters with ") countersEntered) ["creature", "artifact", "artifact creature", "permanent"])

-- | The counters a permanent enters with.
countersEntered :: Grammar Ending
countersEntered = Grammar.partial (\r -> case r of EntryRewrite.WithCounters x -> Just (Laden x); _ -> Nothing) (\e -> case e of Laden x -> Just (EntryRewrite.WithCounters x); _ -> Nothing) Static.laden

-- | A rule with what mana may be spent under it (CR 118.14, CR 609.4b).
funded :: Grammar CastFromZone.CastFromZone -> Grammar CastFromZone.CastFromZone
funded g = Grammar.embed (\(c, how) -> c {CastFromZone.spending = how}) (\c -> Just (c {CastFromZone.spending = ManaSpending.AsProduced}, CastFromZone.spending c)) (Grammar.both g Pile.spendable)

-- | What is paid besides (CR 118.8), and what becomes of the spells: "by
-- sacrificing a creature in addition to paying their other costs. If a spell cast
-- this way would be put into your graveyard, exile it instead".
termed :: Oracle.Filter.Number -> Grammar CastFromZone.CastFromZone -> Grammar CastFromZone.CastFromZone
termed number g =
  let make (c, more) = c {CastFromZone.additionalCosts = besides (filter (/= Filter.Not Filter.IsSource)) more}
      match c = (c {CastFromZone.additionalCosts = []}, besides (Filter.Not Filter.IsSource :) (CastFromZone.additionalCosts c))
      -- "Three other cards" are other than the spell, no longer there as costs are
      -- paid (CR 601.2a, CR 601.2h).
      besides change = fmap (\cost -> case cost of CostComponent.MoveCardsFromGraveyard m -> CostComponent.MoveCardsFromGraveyard m {MoveCardsFromGraveyard.whichCards = Noun.conjunction (change (filter (/= Filter.And []) (Noun.conjuncts (MoveCardsFromGraveyard.whichCards m))))}; _ -> cost)
      whose = if number == Oracle.Filter.Plural then "their" else "its"
      costs = Grammar.before " by " (Grammar.choice [Grammar.after components (" in addition to paying " <> whose <> " other costs"), Scope.rarely (Grammar.after components (" in addition to " <> whose <> " other costs"))])
      ending =
        Grammar.choice
          [ lived,
            Grammar.before ". if you do, it enters with " countersEntered,
            Scope.rarely entering,
            Grammar.exactly ". if you cast a spell this way, that artifact enters tapped" Tapped,
            Grammar.embed Cheaper (\e -> case e of Cheaper n -> Just n; _ -> Nothing) (Grammar.before ". spells you cast this way cost {" (Grammar.after Grammar.digits "} less to cast")),
            Grammar.exactly ". you can't cast more than one spell this way each turn" Rationed,
            Grammar.exactly ". if a spell cast this way would be put into your graveyard, exile it instead" (Away PlayerRelation.You),
            Grammar.exactly ". if a spell cast this way would be put into a graveyard, exile it instead" (Away PlayerRelation.AnyPlayer)
          ]
   in ended ending (Grammar.embed make (Just . match) (Grammar.both g (Grammar.choice [Grammar.exactly "" [], costs])))

-- | What you may cast or play from another zone, after "you may ": "play lands
-- and cast spells from the top of your library" is two things (CR 305.1, CR
-- 601.3).
played :: Grammar [PlayerEffect.PlayerEffect]
played =
  let castings = Grammar.embed (\(f, zone) -> opened zone f) (\c -> fmap ((,) (CastFromZone.matching c)) (CastFromZone.from c))
      lands = Grammar.embed (pure . PlayerEffect.PlayLandsFrom) (\es -> case es of [PlayerEffect.PlayLandsFrom zone] -> Just zone; _ -> Nothing)
      both =
        Grammar.partial
          (\c -> fmap (\zone -> [PlayerEffect.PlayLandsFrom zone, PlayerEffect.CastFrom c]) (CastFromZone.from c))
          (\es -> case es of [PlayerEffect.PlayLandsFrom zone, PlayerEffect.CastFrom c] -> Monad.guard (CastFromZone.from c == Just zone) *> Just c; _ -> Nothing)
          . ended (Grammar.choice [lived, entering])
          . castings
      -- "If you cast a creature spell this way, that creature enters with an
      -- additional +1/+1 counter on it", of some of the spells.
      severed =
        Grammar.partial
          ( \((f, zone), rewrite) -> case rewrite of
              EntryRewrite.WithCounters counters -> Just [PlayerEffect.PlayLandsFrom zone, PlayerEffect.CastFrom (opened zone (also f creature)) {CastFromZone.entersWith = Just counters}, PlayerEffect.CastFrom (opened zone (also f (Filter.Not creature)))]
              _ -> Nothing
          )
          ( \es -> case es of
              [PlayerEffect.PlayLandsFrom zone, PlayerEffect.CastFrom a, PlayerEffect.CastFrom b]
                | Just counters <- CastFromZone.entersWith a,
                  Foldable.elem creature (Noun.conjuncts (CastFromZone.matching a)),
                  f <- Noun.conjunction (List.delete creature (Noun.conjuncts (CastFromZone.matching a))),
                  a == (opened zone (also f creature)) {CastFromZone.entersWith = Just counters},
                  b == opened zone (also f (Filter.Not creature)) ->
                    Just ((f, zone), EntryRewrite.WithCounters counters)
              _ -> Nothing
          )
          (Grammar.both (Grammar.before "play lands and cast " (Grammar.both spells places)) (Grammar.before ". if you cast a creature spell this way, that creature enters with " Static.laden))
      creature = Filter.HasCardType CardType.Creature
      also f g = Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> [g])
      -- "If you cast a spell this way, you may cast it as though it had flash".
      hasty =
        Grammar.partial
          (\c -> fmap (\zone -> [PlayerEffect.CastFrom c, PlayerEffect.CastAsThoughItHadFlash (within zone c) Nothing]) (CastFromZone.from c))
          (\es -> case es of [PlayerEffect.CastFrom c, PlayerEffect.CastAsThoughItHadFlash f Nothing] -> Monad.guard (fmap (\zone -> within zone c) (CastFromZone.from c) == Just f) *> Just c; _ -> Nothing)
      within zone c = Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts (CastFromZone.matching c)) <> [Filter.IsInZone (InZone.zone zone)])
      -- "You may cast cards exiled with ~ and you may cast them as though they had
      -- flash".
      hastily =
        Grammar.partial
          (\c -> Just [PlayerEffect.CastFrom c, PlayerEffect.CastAsThoughItHadFlash Exiled.linked Nothing])
          (\es -> case es of [PlayerEffect.CastFrom c, PlayerEffect.CastAsThoughItHadFlash f Nothing] | f == Exiled.linked -> Just c; _ -> Nothing)
          (funded (Grammar.exactly ("cast cards exiled with " <> Reference.self <> " and you may cast them as though they had flash") (banished (Filter.And []))))
      -- Lands of a kind, and spells of the same kind.
      kindred =
        Grammar.partial
          (\((f, g), zone) -> Monad.guard (g /= Filter.And [] && f == Noun.conjunction (Noun.conjuncts g <> [land])) *> Just (opened zone g) {CastFromZone.verb = PermissionVerb.Play})
          (\c -> Monad.guard (CastFromZone.matching c /= Filter.And []) *> fmap (\zone -> ((Noun.conjunction (Noun.conjuncts (CastFromZone.matching c) <> [land]), CastFromZone.matching c), zone)) (CastFromZone.from c))
          (Grammar.both (Grammar.before "play " (Grammar.both (Grammar.after some " and cast ") spells)) places)
      -- "Forests", which no spell is.
      forests =
        Grammar.partial
          (\(f, zone) -> Just (opened zone f) {CastFromZone.verb = PermissionVerb.Play})
          (\c -> Monad.guard (CastFromZone.verb c == PermissionVerb.Play) *> fmap ((,) (CastFromZone.matching c)) (CastFromZone.from c))
          (Grammar.both (Grammar.before "play " (Grammar.admitting (const isForest) some)) places)
      land = Filter.HasCardType CardType.Land
      isForest f = case f of
        Filter.HasSubtype s -> Becoming.isBasic s
        _ -> False
      some = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      everything :: Grammar ((), InZone.InZone) -> Grammar (Noun.Conjunct, InZone.InZone)
      everything = Grammar.partial (\((), zone) -> Just (Filter.And [], zone)) (\(f, zone) -> Monad.guard (f == Filter.And []) *> Just ((), zone))
   in Grammar.choice
        [ casts (termed Oracle.Filter.Plural (castings (Grammar.before "cast " (Grammar.both spells places)))),
          lands (Grammar.before "play lands" places),
          both (Grammar.before "play lands and cast " (Grammar.both spells places)),
          Scope.rarely (both (everything (Grammar.both (Grammar.word "play cards") places))),
          severed,
          casts (Grammar.choice [kindred, forests]),
          casts (termed Oracle.Filter.Plural (funded linked)),
          casts (funded stowed),
          casts (termed Oracle.Filter.Plural (Grammar.choice (fmap (\(how, words_) -> Grammar.exactly ("play lands and cast spells from among cards in your graveyard " <> words_ <> " this turn") (strewn how) {CastFromZone.verb = PermissionVerb.Play}) departures))),
          hasty (Grammar.after (castings (Grammar.before "cast " (Grammar.both spells places))) ". if you cast a spell this way, you may cast it as though it had flash"),
          hastily
        ]

-- | Cards of your graveyard, by how they left your library this turn.
strewn :: LibraryDeparture.LibraryDeparture -> CastFromZone.CastFromZone
strewn how = opened (InZone.MkInZone Zone.Graveyard Reference.you) (Filter.LeftLibraryThisTurn how)

departures :: [(LibraryDeparture.LibraryDeparture, String)]
departures = [(LibraryDeparture.Surveilled, "you've surveilled"), (LibraryDeparture.Milled, "that were milled")]

-- | "Play lands and cast noncreature spells from among cards you exiled that
-- have fetch counters on them": cards in exile, by the counters on them.
stowed :: Grammar CastFromZone.CastFromZone
stowed =
  let exile = InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)
      land = Filter.HasCardType CardType.Land
      none = Filter.And []
      make ((verb, f), ((pool, whose), counters)) =
        let kind = if verb == PermissionVerb.Play && f /= none then [Filter.Or [land, f]] else filter (/= none) (Noun.conjuncts f)
         in (opened exile (Noun.conjunction (counters : whose <> kind))) {CastFromZone.verb = verb, CastFromZone.pool = pool}
      match c = do
        let (counters, others) = List.partition isCounters (Noun.conjuncts (CastFromZone.matching c))
            (whose, kind) = List.partition (\f -> Foldable.elem f [Exiled.owned, theirs, Filter.Not Exiled.owned]) others
        borne <- case counters of [f] -> Just f; _ -> Nothing
        f <- case (CastFromZone.verb c, kind) of
          (PermissionVerb.Play, [Filter.Or [l, g]]) | l == land -> Just g
          (PermissionVerb.Play, _ : _) -> Nothing
          _ -> Just (Noun.conjunction kind)
        let read_ = ((CastFromZone.verb c, f), ((CastFromZone.pool c, whose), borne))
        Monad.guard (plain (make read_) == plain c) *> Just read_
      plain c = c {CastFromZone.matching = Filter.And (List.sort (Noun.conjuncts (CastFromZone.matching c)))}
      isCounters f = case f of Filter.HasCounters {} -> True; _ -> False
      theirs = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.Opponent)
      held pool whose before_ after_ = Grammar.both (Grammar.exactly before_ (pool, whose)) (Grammar.after (CounterWord.borne Oracle.Filter.Plural) after_)
      cards =
        Grammar.choice
          [ held PermissionPool.EveryCard [Exiled.owned] "cards you own in exile with " "",
            held PermissionPool.EveryCard [theirs] "cards in exile your opponents own with " "",
            held PermissionPool.EveryCard [Filter.Not Exiled.owned] "cards you don't own with " " from exile",
            held PermissionPool.ExiledByYou [] "cards you exiled that have " ""
          ]
      deed verb = Grammar.partial (\f -> Just (verb, f)) (\(v, f) -> Monad.guard (v == verb) *> Just f)
   in Grammar.partial (Just . make) match $
        Grammar.choice
          [ Grammar.both (deed PermissionVerb.Play (Grammar.before "play lands and cast " (Grammar.after spells " from among "))) cards,
            Grammar.both (deed PermissionVerb.Cast (Grammar.before "cast " (Grammar.after spells " from among "))) cards,
            Grammar.both (deed PermissionVerb.Play (Grammar.exactly "play " none)) cards
          ]

-- | "Cast a creature spell from among cards exiled with ~ without paying its mana
-- cost", "cast a creature spell from your graveyard", one alone.
lone :: Grammar [PlayerEffect.PlayerEffect]
lone =
  let make (c, price) = c {CastFromZone.limit = PermissionLimit.OncePerEffect, CastFromZone.alternativeCost = price}
      match c = Monad.mfilter ((== c) . make) (Just (c {CastFromZone.limit = PermissionLimit.Unlimited, CastFromZone.alternativeCost = Nothing}, CastFromZone.alternativeCost c))
      free = Grammar.choice [Grammar.exactly "" Nothing, Grammar.exactly " without paying its mana cost" (Just costless)]
      own c = (banished c) {CastFromZone.from = Just (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer))}
      pile = Grammar.partial (Just . own) (\c -> Monad.guard (own (CastFromZone.matching c) == c) *> Just (CastFromZone.matching c)) (Grammar.before "cast " (Grammar.after (Cost.articled Noun.Spell) (" from among cards exiled with " <> Reference.self)))
      played_ = Grammar.partial (\() -> Just (own (Filter.And [])) {CastFromZone.verb = PermissionVerb.Play}) (\c -> Monad.guard (c == (own (Filter.And [])) {CastFromZone.verb = PermissionVerb.Play}) *> Just ()) (Grammar.word ("play a card exiled with " <> Reference.self))
   in casts (Grammar.partial (Just . make) match (Grammar.choice [Grammar.both (Grammar.choice [pile, played_]) free, Grammar.both single (Grammar.exactly "" Nothing)]))

-- | "Cast a creature spell from your graveyard".
single :: Grammar CastFromZone.CastFromZone
single =
  let theirs s = Grammar.choice (places : foldMap (\slot -> [Grammar.exactly " from that player's graveyard" (InZone.MkInZone Zone.Graveyard (PlayerRef.InSlot slot))]) (Scope.person s))
      place = Grammar.MkGrammar {Grammar.opens = Grammar.starting [" from "], Grammar.parse = \s t -> Grammar.parse (theirs s) s t, Grammar.render = \s z -> Grammar.render (theirs s) s z}
   in Grammar.embed (\(f, zone) -> opened zone f) (\c -> fmap ((,) (CastFromZone.matching c)) (CastFromZone.from c)) (Grammar.before "cast " (Grammar.both (Cost.articled Noun.Spell) place))

-- | Nothing paid, rather than a mana cost (CR 118.9).
costless :: PermissionCost.PermissionCost
costless = PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])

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
      -- An emblem's are what its creator exiled (CR 607.1d).
      created =
        Grammar.admitting (\s _ -> Scope.quoted s && Set.member Filter.IsEmblem (Scope.kinds s)) $
          Grammar.exactly ("play cards exiled with " <> Reference.granter) (banished (Filter.And [])) {CastFromZone.verb = PermissionVerb.Play, CastFromZone.pool = PermissionPool.InExiledPile ExiledPile.OfCreator}
   in Grammar.choice . (: [created]) . Grammar.embed make match $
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
  let make (limit, ((verb, f), zone)) = (opened zone f) {CastFromZone.limit = limit, CastFromZone.verb = verb}
      match c = fmap (\zone -> (CastFromZone.limit c, ((CastFromZone.verb c, CastFromZone.matching c), zone))) (CastFromZone.from c)
      verbed verb = Grammar.partial (\f -> Just (verb, f)) (\(v, f) -> Monad.guard (v == verb) *> Just f)
      isLand f = Foldable.elem (Filter.HasCardType CardType.Land) (Noun.conjuncts f)
      taken = Grammar.choice [verbed PermissionVerb.Cast (Grammar.before "cast " (Cost.articled Noun.Spell)), verbed PermissionVerb.Play (Grammar.before "play " (Grammar.admitting (const isLand) (Cost.articled Noun.Permanent)))]
      -- "With mana value less than or equal to the number of quest counters on ~".
      bounded =
        Grammar.partial
          (\(c, q) -> Just c {CastFromZone.matching = under (CastFromZone.matching c), CastFromZone.amount = Just q})
          (\c -> do q <- CastFromZone.amount c; f <- unbound (CastFromZone.matching c); Just (c {CastFromZone.matching = f, CastFromZone.amount = Nothing}, q))
          (Grammar.both (Grammar.embed make match (Grammar.both limits (Grammar.both taken places))) (Grammar.before " with mana value less than or equal to " Count.amount))
      -- "If it shares a card type with a card exiled with ~".
      alike =
        Grammar.partial
          (\(c, f) -> Just c {CastFromZone.matching = Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts (CastFromZone.matching c)) <> [f])})
          (\c -> case List.partition (Maybe.isJust . Noun.likenessOf) (Noun.conjuncts (CastFromZone.matching c)) of ([f], fs) -> Just (c {CastFromZone.matching = Noun.conjunction fs}, f); _ -> Nothing)
          (Grammar.both (Grammar.embed make match (Grammar.both limits (Grammar.both taken places))) (Grammar.before " if it" (Noun.akinAs " shares " " doesn't share ")))
      limiting = Grammar.embed (\(limit, c) -> c {CastFromZone.limit = limit}) (\c -> Just (CastFromZone.limit c, c {CastFromZone.limit = PermissionLimit.Unlimited})) . Grammar.both limits
      milled = Grammar.choice (fmap (\(how, words_) -> Grammar.exactly ("cast a spell from among cards in your graveyard " <> words_ <> " this turn") (strewn how)) departures)
      -- "Cast a permanent spell from among noncreature permanent cards in your
      -- graveyard".
      sifted =
        Grammar.partial
          (\((f, g), zone) -> do rest <- lacking (cardly f) g; Just (opened zone (Noun.conjunction (rest <> bare f))))
          (\c -> do (rest, f) <- List.unsnoc (bare (CastFromZone.matching c)); Monad.guard (Foldable.length (kinds f) > 4) *> fmap ((,) (f, Noun.conjunction (rest <> [cardly f]))) (CastFromZone.from c))
          (Grammar.whereSaid [" cards in your graveyard"] (Grammar.both (Grammar.both (Grammar.before "cast " (Grammar.after (Cost.articled Noun.Spell) " from among ")) (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))) (Grammar.exactly " in your graveyard" (InZone.MkInZone Zone.Graveyard Reference.you))))
      -- A permanent card may be a land, which no spell is (CR 110.4a).
      cardly f = Filter.Or (List.sort (Filter.HasCardType CardType.Land : kinds f))
      kinds f = case f of Filter.Or fs -> fs; _ -> [f]
      lacking what g = case List.unsnoc (bare g) of
        Just (rest@(_ : _), final) | Filter.Or (List.sort (kinds final)) == what -> Just rest
        _ -> Nothing
      bare = filter (/= Filter.And []) . Noun.conjuncts
      -- Whose ability exiled it, not whose card it is (CR 109.5).
      kept =
        Grammar.partial
          (\f -> Just (opened (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)) f) {CastFromZone.verb = PermissionVerb.Play, CastFromZone.pool = PermissionPool.ExiledByYou})
          (\c -> Monad.guard (CastFromZone.verb c == PermissionVerb.Play && CastFromZone.pool c == PermissionPool.ExiledByYou) *> Just (CastFromZone.matching c))
          (Grammar.before "play a card from exile with " (Grammar.after (CounterWord.borne Oracle.Filter.Singular) " if it was exiled by an ability you controlled"))
   in casts . Grammar.choice $
        [ termed Oracle.Filter.Singular (Grammar.embed make match (Grammar.both limits (Grammar.both taken places))),
          limiting landOr,
          bounded,
          alike,
          limiting milled,
          limiting sifted,
          limiting (Grammar.exactly ("play a land or cast a spell from among the cards exiled with " <> Reference.self <> " without paying its mana cost") (banished (Filter.And [])) {CastFromZone.verb = PermissionVerb.Play, CastFromZone.alternativeCost = Just costless}),
          limiting (funded kept)
        ]

-- | "Play a historic land or cast a historic permanent spell from your graveyard":
-- one or the other, what both are said to be being said of either.
landOr :: Grammar CastFromZone.CastFromZone
landOr =
  let land = Filter.HasCardType CardType.Land
      bare = filter (/= Filter.And []) . Noun.conjuncts
      make ((f, g), (zone, more)) =
        let shared = List.intersect (bare f) (bare g)
            (fs, gs) = (bare f List.\\ shared, bare g List.\\ shared)
            kind = if Foldable.null gs then [] else [Filter.Or [Noun.conjunction fs, Noun.conjunction gs]]
         in Monad.guard (not (Foldable.null gs) || fs == [land]) *> Just (opened zone (Noun.conjunction (kind <> shared <> more))) {CastFromZone.verb = PermissionVerb.Play}
      match c = do
        zone <- CastFromZone.from c
        let (more, fs) = List.partition (== unearthed) (Noun.conjuncts (CastFromZone.matching c))
            (kinds, shared) = List.partition isEither fs
            isEither x = case x of
              Filter.Or [a, _] -> Foldable.elem land (Noun.conjuncts a)
              _ -> False
        (a, b) <- case kinds of
          [] -> Just ([land], [])
          [Filter.Or [x, y]] -> Just (Noun.conjuncts x, Noun.conjuncts y)
          _ -> Nothing
        let read_ = ((Noun.conjunction (a <> filter (/= Filter.And []) shared), Noun.conjunction (b <> filter (/= Filter.And []) shared)), (zone, more))
        Monad.guard (make read_ == Just c) *> Just read_
      -- Put there from your library this turn, milled or not.
      unearthed = Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Graveyard, EnteredZone.from = Set.singleton Zone.Library, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}
      isLand = Foldable.elem land . Noun.conjuncts
      played_ = Grammar.before "play " (Grammar.admitting (const isLand) (Cost.articled Noun.Permanent))
      cast_ = Grammar.before " or cast " (Cost.articled Noun.Spell)
      whence :: Grammar (InZone.InZone, [Noun.Conjunct])
      whence = Grammar.choice [Grammar.partial (Just . flip (,) []) (\(zone, more) -> Monad.guard (Foldable.null more) *> Just zone) places, Grammar.exactly " from among cards in your graveyard that were put there from your library this turn" (InZone.MkInZone Zone.Graveyard Reference.you, [unearthed])]
      -- "A land from your graveyard or cast a permanent spell from your graveyard".
      twice = Grammar.partial (\(((f, z), g), (zone, more)) -> Monad.guard (z == zone && Foldable.null more) *> Just ((f, g), (zone, more))) (\((f, g), (zone, more)) -> Monad.guard (Foldable.null more) *> Just (((f, zone), g), (zone, more))) (Grammar.both (Grammar.both (Grammar.both played_ places) cast_) whence)
   in Grammar.partial make match (Grammar.choice [Grammar.both (Grammar.both played_ cast_) whence, Scope.rarely twice])

-- | "During each player's turn, that player may play a land or cast a spell from
-- among cards exiled with ~": one each turn, for whoever's turn it is.
inTurn :: Grammar [PlayerStaticAbility.PlayerStaticAbility]
inTurn =
  let make c = [(Static.binding PlayerRelation.You (PlayerEffect.CastFrom c)) {PlayerStaticAbility.scope = PlayerScope.InRole PlayerRole.Active}]
      match rs = case rs of
        [r] | PlayerEffect.CastFrom c <- PlayerStaticAbility.effect r -> Just c
        _ -> Nothing
      each c = c {CastFromZone.limit = PermissionLimit.OnceEachTurn}
      theirs g = Grammar.choice [funded g, Grammar.embed (\c -> c {CastFromZone.spending = ManaSpending.AnyColor ManaFilter.Any}) (\c -> Just c {CastFromZone.spending = ManaSpending.AsProduced}) (Grammar.after g ", and they may spend mana as though it were mana of any color to cast that spell")]
   in Grammar.embed make match . Grammar.before "during each player's turn, that player may " . theirs $
        Grammar.choice
          [ Grammar.exactly ("play a land or cast a spell from among cards exiled with " <> Reference.self) (each (banished (Filter.And []))) {CastFromZone.verb = PermissionVerb.Play},
            Grammar.exactly ("cast a spell from among the cards they don't own exiled with " <> Reference.self) (each (banished (Filter.Not (Filter.HeldByRecipient Holder.Owner))))
          ]

-- | Spells whose mana value is no more than the number the rule holds, and those
-- spells without the bound.
under :: Noun.Conjunct -> Noun.Conjunct
under f = Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> [noMore])

unbound :: Noun.Conjunct -> Maybe Noun.Conjunct
unbound f = Monad.guard (Foldable.elem noMore (Noun.conjuncts f)) *> Just (Noun.conjunction (List.delete noMore (Noun.conjuncts f)))

noMore :: Noun.Conjunct
noMore = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost Operand.EnclosingAmount)

-- | Spells cast as though they had flash (CR 601.3b), given the words after
-- them.
hastened :: String -> Grammar [PlayerEffect.PlayerEffect]
hastened late = Grammar.embed (\f -> [PlayerEffect.CastAsThoughItHadFlash f Nothing]) (\es -> case es of [PlayerEffect.CastAsThoughItHadFlash f _] -> Just f; _ -> Nothing) (Grammar.before "cast " (Grammar.after spells (late <> " as though they had flash")))

-- | Cards cast as another card (CR 601.3, 707.2): "cast creature cards from your
-- hand as though they were the card Mulldrifter".
disguised :: Grammar [PlayerEffect.PlayerEffect]
disguised =
  Grammar.embed
    (\(f, name) -> [PlayerEffect.PlayAsCopy (PlayAsCopy.MkPlayAsCopy (Filter.And [f, Filter.IsInZone Zone.Hand]) (Filter.HasName name) CopiedFrom.OracleReference PlayedAs.SpellOfChoice PermissionLimit.Unlimited)])
    (\es -> case es of [PlayerEffect.PlayAsCopy (PlayAsCopy.MkPlayAsCopy (Filter.And [f, Filter.IsInZone Zone.Hand]) (Filter.HasName name) CopiedFrom.OracleReference PlayedAs.SpellOfChoice PermissionLimit.Unlimited)] -> Just (f, name); _ -> Nothing)
    (Grammar.before "cast " (Grammar.both (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) " from your hand as though they were the card ") Reference.cardName))

-- | What spells may be cast for rather than their mana cost (CR 118.9): "you may
-- pay {W}{U}{B}{R}{G} rather than pay the mana cost for spells you cast", "you
-- may cast spells from your hand without paying their mana costs".
unpriced :: Grammar [PlayerEffect.PlayerEffect]
unpriced =
  let -- "A spell you cast with mana value X or less, where X is ...".
      bounded =
        Grammar.partial
          (\(c, q) -> Just c {FreeCast.spells = under (FreeCast.spells c), FreeCast.amount = Just q})
          (\c -> do q <- FreeCast.amount c; f <- unbound (FreeCast.spells c); Just (c {FreeCast.spells = f, FreeCast.amount = Nothing}, q))
          (Grammar.both (traded Oracle.Filter.Singular) (Grammar.before " with mana value X or less, where X is " Count.amount))
      -- What you cast that way is yours to cast from there (CR 601.3).
      either_ = Filter.And [Filter.Or (fmap Filter.IsInZone [Zone.Hand, Zone.Library]), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)]
      wherever = Grammar.exactly "cast a spell from your hand or the top of your library without paying its mana cost" (waiving either_)
   in Grammar.choice
        [ waived (Grammar.both (Grammar.exactly "you may " PermissionLimit.Unlimited) (Grammar.choice [traded Oracle.Filter.Plural, gratis Oracle.Filter.Plural])),
          waived (Grammar.both limits (Grammar.choice [traded Oracle.Filter.Singular, gratis Oracle.Filter.Singular, bounded, wherever]))
        ]

-- | How often one is, in the words opening the sentence.
limits :: Grammar PermissionLimit.PermissionLimit
limits = Grammar.choice [Grammar.exactly "once during each of your turns, you may " PermissionLimit.OnceEachOfYourTurns, Grammar.exactly "once each turn, you may " PermissionLimit.OnceEachTurn]

-- | One rule alone.
waived :: Grammar (PermissionLimit.PermissionLimit, FreeCast.FreeCast) -> Grammar [PlayerEffect.PlayerEffect]
waived =
  Grammar.partial
    (\(limit, c) -> Just [PlayerEffect.PayRatherThanManaCost c {FreeCast.limit = limit}])
    (\es -> case es of [PlayerEffect.PayRatherThanManaCost c] -> Just (FreeCast.limit c, c {FreeCast.limit = PermissionLimit.Unlimited}); _ -> Nothing)

-- | Such spells cast for nothing from anywhere, as often as may be.
waiving :: Noun.Conjunct -> FreeCast.FreeCast
waiving f = FreeCast.MkFreeCast {FreeCast.spells = f, FreeCast.price = costless, FreeCast.instead = [], FreeCast.amount = Nothing, FreeCast.from = Nothing, FreeCast.onlyNth = Nothing, FreeCast.limit = PermissionLimit.Unlimited, FreeCast.asThoughFlash = False}

-- | Spells or one of them, as so many are named.
spellsOr :: Oracle.Filter.Number -> Grammar Noun.Conjunct
spellsOr number = if number == Oracle.Filter.Plural then spells else Cost.articled Noun.Spell

-- | "Pay {1} rather than pay the mana cost for Rune spells you cast", "collect
-- evidence 10 rather than pay the mana cost for spells you cast".
traded :: Oracle.Filter.Number -> Grammar FreeCast.FreeCast
traded number =
  let make ((cost, instead), (f, ((from, away), more))) = (waiving (Noun.conjunction (filter (/= Filter.And []) (Noun.conjuncts f) <> (Monad.guard away *> [exiled]) <> more))) {FreeCast.price = cost, FreeCast.instead = instead, FreeCast.from = from}
      match c =
        let (kept, rest) = List.partition (/= exiled) (Noun.conjuncts (FreeCast.spells c))
            (more, kinds) = if Foldable.elem unowned kept then List.partition (\f -> f == unowned || measures f) kept else ([], kept)
         in Monad.mfilter ((== c) . make) (Just ((FreeCast.price c, FreeCast.instead c), (Noun.conjunction kinds, ((FreeCast.from c, not (Foldable.null rest)), more))))
      -- "That you don't own with mana value 3 or less", after "you cast".
      unowned = Filter.Not Exiled.owned
      measures f = case f of
        Filter.Measures _ -> True
        _ -> False
      described =
        Grammar.choice
          [ Grammar.exactly "" [],
            Grammar.exactly " that you don't own" [unowned],
            Grammar.partial (\((), f) -> Just [unowned, f]) (\fs -> case fs of [a, f] | a == unowned -> Just ((), f); _ -> Nothing) (Grammar.both (Grammar.word " that you don't own with ") Noun.measured)
          ]
      exiled = Filter.IsInZone Zone.Exile
      stated = Grammar.partial (\p -> Just (p, [])) (\(p, cs) -> Monad.guard (Foldable.null cs) *> Just p)
      done = Grammar.partial (\c -> Just (costless, [c])) (\(p, cs) -> case cs of [c] | p == costless -> Just c; _ -> Nothing)
      amount = Grammar.partial (Just . PermissionCost.InsteadOfManaCost) (\p -> case p of PermissionCost.InsteadOfManaCost k -> Just k; PermissionCost.PayManaValue _ -> Nothing) Pricing.amount
      price = Grammar.choice [stated (Grammar.before "pay " amount), stated (Grammar.exactly "pay {0}" costless), done (Cost.lowered Cost.component)]
      whence =
        Grammar.choice
          [ Grammar.exactly " you cast" (Nothing, False),
            Scope.rarely (Grammar.exactly " that you cast" (Nothing, False)),
            Grammar.exactly " you cast from your hand" (Just Zone.Hand, False),
            Grammar.exactly " you cast from exile" (Nothing, True)
          ]
   in Grammar.partial (Just . make) match (Grammar.both (Grammar.after price " rather than pay the mana cost for ") (Grammar.both (spellsOr number) (Grammar.both whence described)))

-- | "Cast Dragon spells without paying their mana costs", "cast a spell from your
-- hand by paying life equal to its mana value rather than paying its mana cost".
gratis :: Oracle.Filter.Number -> Grammar FreeCast.FreeCast
gratis number =
  let several = number == Oracle.Filter.Plural
      make ((f, from), ((price, instead), hasty)) = (waiving f) {FreeCast.from = from, FreeCast.price = price, FreeCast.instead = instead, FreeCast.asThoughFlash = hasty}
      match c = Monad.mfilter ((== c) . make) (Just ((FreeCast.spells c, FreeCast.from c), ((FreeCast.price c, FreeCast.instead c), FreeCast.asThoughFlash c)))
      rather = if several then " rather than paying their mana costs" else " rather than paying its mana cost"
      traded_ = Grammar.partial (\c -> Just (costless, [c])) (\(p, cs) -> case cs of [c] | p == costless -> Just c; _ -> Nothing) (Grammar.before " by " (Grammar.after (gerund (Cost.lowered Cost.component)) rather))
      life :: Grammar (PermissionCost.PermissionCost, [Component])
      life = Grammar.exactly (" by paying life equal to " <> (if several then "their" else "its") <> " mana value" <> rather) (PermissionCost.PayManaValue ManaValuePayment.Life, [])
      priced = Grammar.choice [Grammar.exactly (if several then " without paying their mana costs" else " without paying its mana cost") (costless, []), life, traded_]
      flash =
        Grammar.choice
          [ Grammar.exactly "" False,
            Grammar.exactly (if several then " and as though they had flash" else " and as though it had flash") True,
            Scope.rarely (Grammar.exactly ". if you cast a spell this way, you may cast it as though it had flash" True)
          ]
      whence = Grammar.choice [Grammar.exactly "" Nothing, Grammar.exactly " from your hand" (Just Zone.Hand)]
   in Grammar.partial (Just . make) match (Grammar.both (Grammar.before "cast " (Grammar.both (Grammar.admitting (const (Foldable.notElem (Filter.IsInZone Zone.Exile) . Noun.conjuncts)) (spellsOr number)) whence)) (Grammar.both priced flash))

-- | A rule for players, or two in one sentence, and when it applies (CR 604.1).
rules :: Grammar [PlayerStaticAbility.PlayerStaticAbility]
rules =
  let make (gate, (who, es)) = fmap (\e -> (Static.binding who e) {PlayerStaticAbility.condition = gate}) es
      match as = case as of
        a : _ -> Just (PlayerStaticAbility.condition a, (Maybe.fromMaybe PlayerRelation.You (Static.whomever a), fmap PlayerStaticAbility.effect as))
        [] -> Nothing
      of_ :: PlayerRelation.PlayerRelation -> Grammar [PlayerEffect.PlayerEffect] -> Grammar (PlayerRelation.PlayerRelation, [PlayerEffect.PlayerEffect])
      of_ relation = Grammar.partial (\es -> Just (relation, es)) (\(who, es) -> Monad.guard (who == relation) *> Just es)
      extra = [PlayerEffect.PlayAdditionalLands (LandAllowance.Additional (Quantity.Literal 1))]
      said =
        Grammar.choice
          [ of_ PlayerRelation.You (Grammar.before "you may " (Grammar.choice [played, hastened "", disguised])),
            of_ PlayerRelation.You once,
            of_ PlayerRelation.You unpriced,
            of_ PlayerRelation.AnyPlayer (Grammar.before "any player may " (Grammar.choice [hastened "", waived (Grammar.both (Grammar.exactly "" PermissionLimit.Unlimited) (gratis Oracle.Filter.Plural))])),
            of_ PlayerRelation.AnyPlayer (Scope.rarely (Grammar.before "players may " (hastened ""))),
            of_ PlayerRelation.You (Grammar.exactly "you may play an additional land on each of your turns" extra),
            of_ PlayerRelation.AnyPlayer (Grammar.exactly "each player may play an additional land on each of their turns" extra),
            of_ PlayerRelation.AnyPlayer (Scope.rarely (Grammar.exactly "each player may play an additional land during each of their turns" extra)),
            of_ PlayerRelation.You (Grammar.before "you may " looked)
          ]
      held = Grammar.before "as long as " Condition.condition
      opening = Grammar.choice [Pricing.turns, held, together (Grammar.both (Grammar.after Pricing.turns ", ") (Grammar.choice [held, Scope.rarely (Grammar.before "if " Condition.condition)]))]
      together = Grammar.partial (\(a, b) -> Just (Condition.Type.All [a, b])) (\c -> case c of Condition.Type.All [a, b] -> Just (a, b); _ -> Nothing)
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
          inTurn,
          topmost,
          Scope.rarely (watched "the cards"),
          -- CR 104.2b, CR 104.3.
          Grammar.exactly "you can't lose the game and your opponents can't win the game" [Static.binding PlayerRelation.You (PlayerEffect.Precluded GameOutcome.Lose), Static.binding PlayerRelation.Opponent (PlayerEffect.Precluded GameOutcome.Win)]
        ]

-- | "As long as the top card of your library is a creature card, you may look at
-- it any time and you may cast it", or as long as the source is that card, which
-- it says from there (CR 113.6b).
topmost :: Grammar [PlayerStaticAbility.PlayerStaticAbility]
topmost =
  let library = InZone.MkInZone Zone.Library Reference.you
      make (from, c) = fmap (\e -> (Static.binding PlayerRelation.You e) {PlayerStaticAbility.condition = Just c, PlayerStaticAbility.functionsFrom = from}) [shownTop, PlayerEffect.CastFrom (opened library (Filter.And []))]
      match rs = do
        r <- Maybe.listToMaybe rs
        fmap ((,) (PlayerStaticAbility.functionsFrom r)) (PlayerStaticAbility.condition r)
      itself = Grammar.exactly (Reference.self <> " is the top card of your library") (Set.singleton Zone.Library, PlayerCondition.atop Filter.IsSource)
      other = Grammar.partial (Just . (,) Set.empty) (\(from, c) -> Monad.guard (Set.null from) *> Just c) (Grammar.admitting (const PlayerCondition.isAtop) Condition.condition)
   in Grammar.mentioning ", you may look at it any time and you may cast it" . Grammar.embed make match $
        Grammar.before "as long as " (Grammar.after (Grammar.choice [itself, other]) ", you may look at it any time and you may cast it")

shownTop :: PlayerEffect.PlayerEffect
shownTop = PlayerEffect.Shows Shows.MkShows {Shows.cards = ShownCards.TopOfLibrary, Shows.to = Audience.ThatPlayer, Shows.matching = Nothing}

-- | "Look at the top card of your library any time, and you may cast spells from
-- the top of your library".
looked :: Grammar [PlayerEffect.PlayerEffect]
looked =
  Grammar.partial (Just . (shownTop :)) (\es -> case es of e : rest@(_ : _) | e == shownTop -> Just rest; _ -> Nothing) $
    Grammar.choice [Grammar.before "look at the top card of your library any time, and you may " played, Scope.rarely (Grammar.before "look at the top card of your library any time and you may " played)]

-- | What an instruction lets you do for the rest of the turn (CR 611.2a): "you
-- may play an additional land this turn".
allowed :: Grammar [PlayerEffect.PlayerEffect]
allowed =
  let extra = Grammar.embed (\n -> [PlayerEffect.PlayAdditionalLands (LandAllowance.Additional n)]) (\es -> case es of [PlayerEffect.PlayAdditionalLands (LandAllowance.Additional n)] -> Just n; _ -> Nothing)
      lands = Grammar.choice [Grammar.exactly "an additional land" (Quantity.Literal 1), Grammar.after (Grammar.choice [Number.literal Number.several, Grammar.before "up to " (Number.literal Number.several)]) " additional lands"]
      lent = Grammar.partial (\(es, how) -> traverse (\e -> case e of PlayerEffect.CastFrom c -> Just (PlayerEffect.CastFrom c {CastFromZone.spending = how}); _ -> Nothing) es) (\es -> case es of [PlayerEffect.CastFrom c] -> Just ([PlayerEffect.CastFrom c {CastFromZone.spending = ManaSpending.AsProduced}], CastFromZone.spending c); _ -> Nothing)
   in Grammar.choice
        [ Grammar.before "you may " (Grammar.choice [extra (Grammar.before "play " (Grammar.after lands " this turn")), hastened " this turn", Grammar.after played " this turn"]),
          Grammar.before "you may " (lent (Grammar.both (Grammar.after lone " this turn") Pile.spendable)),
          Grammar.before "until end of turn, you may " (Grammar.choice [played, looked, hastened "", lone, waived (Grammar.both (Grammar.exactly "" PermissionLimit.Unlimited) (gratis Oracle.Filter.Plural))])
        ]
