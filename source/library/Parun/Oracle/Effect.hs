{-# LANGUAGE Safe #-}

-- Instructions (Parun.Types.Effect) as the sentences Oracle text prints them
-- in, and the clauses, modes and modal payloads that hold them (CR 608.2c,
-- CR 700.2).
module Parun.Oracle.Effect where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)), (<|))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Continuous as Continuous
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Effect.Object as Object
import qualified Parun.Oracle.Effect.Player as Player
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Keyword as Keyword.Oracle
import qualified Parun.Oracle.Predicate as Predicate
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Zone as Zone

-- | A modal payload's text: its one mode, or the modes as a bulleted list after
-- the instruction to choose (CR 700.2). Modes that each add mana read as one
-- choice of mana: "Add {R} or {W}." (Skyshroud Elf), then whatever they all do
-- besides (Adarkar Wastes). Free: modes that each pump the same creature read
-- as one choice of pump (eitherPump). Not rendered: shared clauses
-- (Modal.shared).
modal :: Target.Context -> Modal.Modal Card.Card Continuous.Ability -> [Text.Text]
modal context m = case (Foldable.toList (Modal.modes m), Modal.selection m) of
  _ | not (Foldable.null (Modal.shared m)) -> []
  ([only], ModeSelection.ChooseExactly 1) | Modal.memory m == ModeMemory.NoMemory -> mode context only
  (modes@(_ : _ : _), selection)
    | Just added' <- traverse manaMode modes,
      (selection, Modal.memory m) == (ModeSelection.ChooseExactly 1, ModeMemory.NoMemory) ->
        [Prose.sentence (Text.pack "add " <> Prose.listing "or" added')]
    | (selection, Modal.memory m) == (ModeSelection.ChooseExactly 1, ModeMemory.NoMemory),
      Just split <- traverse manaThen modes,
      (_, rest) : others <- split,
      Foldable.all ((== rest) . snd) others -> do
        following <- mode context rest
        followedBy context (Prose.sentence (Text.pack "add " <> Prose.listing "or" (fmap fst split))) following
    | otherwise -> do
        heading' <- choose context (Modal.memory m) selection (Foldable.length modes)
        -- Free: "Each mode must target a different player." over plain
        -- targets, or "another target" in each later mode (Balor).
        let differing = do
              plain <- Maybe.maybeToList (differentPlayers modes)
              chosen <- Maybe.maybeToList (Text.stripSuffix (Text.pack " \8212") heading')
              pure (chosen <> Text.pack ". Each mode must target a different player.", plain)
        (heading, listed) <- differing <> [(heading', modes)]
        bodies <- traverse (mode context {Target.breaks = [Text.pack " "]}) listed
        let bulleted = heading <> mconcat (zipWith (\b body -> Text.pack "\n" <> b <> body) (bullets selection) bodies)
        bulleted : (Monad.guard ((selection, Modal.memory m) == (ModeSelection.ChooseExactly 1, ModeMemory.NoMemory)) *> (Maybe.maybeToList (eitherPump bodies) <> Maybe.maybeToList (eitherMana bodies) <> fmap ((heading <>) . mconcat . fmap (Text.pack "\n\8226 " <>)) (Maybe.maybeToList (traverse namedFor bodies))))
  _ -> []

-- | The card a mode is named for, whose text it is: Growth Charm's "Giant
-- Growth".
namedFor :: Text.Text -> Maybe Text.Text
namedFor body =
  lookup body . fmap (Bifunctor.bimap Text.pack Text.pack) $
    [ ("Search your library for a basic land card, put that card onto the battlefield tapped, then shuffle.", "Rampant Growth"),
      ("Target creature gets +3/+3 until end of turn.", "Giant Growth"),
      ("Return target card from your graveyard to your hand.", "Regrowth")
    ]

-- | Modes that each add mana and then say the same, as one choice of mana: "Add
-- {U} or {R}. Spend this mana only to cast a noncreature spell." (The Emperor of
-- Palamecia).
eitherMana :: [Text.Text] -> Maybe Text.Text
eitherMana bodies = do
  let split body = fmap (Text.breakOn (Text.pack ". ")) (Text.stripPrefix (Text.pack "Add ") body)
  adding <- traverse split bodies
  rest <- case ListUtils.nubOrd (fmap snd adding) of
    [rest] | not (Text.null rest) -> Just rest
    _ -> Nothing
  pure (Text.pack "Add " <> Prose.listing "or" (fmap fst adding) <> rest)

-- | Modes that each give the same creature one change until end of turn, as one
-- sentence: "Enchanted creature gets +1/-1 or -1/+1 until end of turn."
-- (Pemmin's Aura).
eitherPump :: [Text.Text] -> Maybe Text.Text
eitherPump bodies = do
  let split body = do
        let (creature, rest) = Text.breakOn (Text.pack " gets ") body
        change <- Text.stripSuffix (Text.pack " until end of turn.") =<< Text.stripPrefix (Text.pack " gets ") rest
        Monad.guard (not (Text.isInfixOf (Text.pack " ") change))
        pure (creature, change)
  pumps <- traverse split bodies
  creature <- case ListUtils.nubOrd (fmap fst pumps) of
    [creature] -> Just creature
    _ -> Nothing
  pure (creature <> Text.pack " gets " <> Prose.listing "or" (fmap snd pumps) <> Text.pack " until end of turn.")

-- | The modes without the exclusions that make each target a different player
-- (CR 700.2): each names one player, and each after the first excludes every
-- slot before it. Nothing for any other list, or for one mode alone.
differentPlayers :: [Mode.Mode Card.Card Continuous.Ability] -> Maybe [Mode.Mode Card.Card Continuous.Ability]
differentPlayers modes =
  let go before rest = case rest of
        [] -> Just []
        m : ms -> case Map.toList (Mode.targetSlots m) of
          [(name, slot)]
            | TargetSlot.pool slot == Pool.Players,
              (excluded, others) <- List.partition (\f -> Foldable.elem f (fmap (Filter.Type.Not . Filter.Type.IsBound) before)) (conjuncts (TargetSlot.filter slot)),
              Foldable.length excluded == Foldable.length before ->
                fmap (m {Mode.targetSlots = Map.singleton name slot {TargetSlot.filter = conjoined others}} :) (go (name : before) ms)
          _ -> Nothing
      conjuncts f = case f of
        Nothing -> []
        Just (Filter.Type.And fs) -> fs
        Just other -> [other]
      conjoined fs = case fs of
        [] -> Nothing
        [f] -> Just f
        _ -> Just (Filter.Type.And fs)
   in if Foldable.length modes > 1 then go [] modes else Nothing

-- | The instruction to choose modes (CR 700.2, 700.2d, 700.2i), given how many
-- there are: "Choose one \8212", "Choose one or both \8212". A condition may
-- replace it: "Choose one. If you have exactly 13 life, you may choose both
-- instead." (Disciple of Perdition), or "choose any number instead"
-- (Inscription of Insight; CR 107.1c admits zero). A spell's board condition is
-- read with or without "as you cast this spell" (Flame of Anor; See Double
-- prints neither).
choose :: Target.Context -> ModeMemory.ModeMemory -> ModeSelection.ModeSelection -> Int -> [Text.Text]
choose context memory selection count =
  let many k = if count == 2 && k == 2 then Text.pack "both" else Prose.cardinal (toInteger k)
   in case (memory, selection) of
        (ModeMemory.ObjectLifetime, ModeSelection.ChooseExactly n) -> [Text.pack "Choose " <> Prose.cardinal (toInteger n) <> Text.pack " that hasn't been chosen \8212"]
        (ModeMemory.ObjectLifetime, _) -> []
        (ModeMemory.ThisTurn, ModeSelection.ChooseExactly n) -> [Text.pack "Choose " <> Prose.cardinal (toInteger n) <> Text.pack " that hasn't been chosen this turn \8212"]
        (ModeMemory.ThisTurn, _) -> []
        (ModeMemory.YourLastCombat, ModeSelection.ChooseExactly n) -> [Text.pack "Choose " <> Prose.cardinal (toInteger n) <> Text.pack " that wasn't chosen during your last combat \8212"]
        (ModeMemory.YourLastCombat, _) -> []
        (ModeMemory.NoMemory, _) -> case selection of
          ModeSelection.ChooseExactly n -> [Text.pack "Choose " <> Prose.cardinal (toInteger n) <> Text.pack " \8212"]
          ModeSelection.ChooseExactlyWithRepeats (Quantity.InSlot slot)
            | slot == Target.xSlot -> [Text.pack "Choose X. You may choose the same mode more than once."]
          ModeSelection.ChooseExactlyWithRepeats (Quantity.Literal n) -> [Text.pack "Choose " <> Prose.cardinal n <> Text.pack ". You may choose the same mode more than once."]
          ModeSelection.ChooseBetween b
            | ChooseBetween.least b == 1, toInteger (ChooseBetween.most b) == toInteger count -> [Text.pack (if count == 2 then "Choose one or both \8212" else "Choose one or more \8212")]
          ModeSelection.ChooseBetweenWithRepeats b
            | ChooseBetween.least b == 0 -> [Text.pack "Choose up to " <> Prose.cardinal (toInteger (ChooseBetween.most b)) <> Text.pack ". You may choose the same mode more than once."]
          ModeSelection.ChooseUpTo (Quantity.InSlot slot)
            | slot == Target.xSlot -> [Text.pack "Choose up to X \8212"]
          ModeSelection.ChoosePawprints cp
            | ChoosePawprints.repeats cp, not (ChoosePawprints.exact cp), Quantity.Literal most <- ChoosePawprints.most cp -> [Text.pack "Choose up to " <> Prose.cardinal most <> Text.pack " {P} worth of modes. You may choose the same mode more than once."]
          ModeSelection.ChooseInstead ci
            | ModeSelection.ChooseExactly n <- ChooseInstead.ordinary ci -> do
                (words', _) <- foldMap (condition context) (ChooseInstead.condition ci)
                casting <-
                  Text.empty : (Monad.guard (Foldable.elem (Text.pack "\n") (Target.breaks context)) *> [Text.pack " as you cast this spell"])
                widened <- case ChooseInstead.instead ci of
                  ModeSelection.ChooseExactly k | k > n -> [Text.pack "choose " <> many k]
                  ModeSelection.ChooseBetween b | ChooseBetween.least b == 1, n == 1, toInteger (ChooseBetween.most b) == toInteger count, count > 2 -> [Text.pack "choose one or more"]
                  ModeSelection.ChooseBetween b | ChooseBetween.least b == 0, toInteger (ChooseBetween.most b) == toInteger count, count > 2 -> [Text.pack "choose any number"]
                  ModeSelection.ChooseBetween b | ChooseBetween.least b == n, ChooseBetween.most b > n -> [Text.pack "you may choose " <> many (ChooseBetween.most b)]
                  _ -> []
                [Text.pack "Choose " <> Prose.cardinal (toInteger n) <> Text.pack ". If " <> words' <> casting <> Text.pack ", " <> widened <> Text.pack " instead."]
          _ -> []

-- | What precedes each mode, in printed order: a bullet, or under CR 700.2i
-- the mode's pawprints (CR 107.18).
bullets :: ModeSelection.ModeSelection -> [Text.Text]
bullets selection = case selection of
  ModeSelection.ChoosePawprints cp -> fmap (\n -> Text.concat (List.genericReplicate n (Text.pack "{P}")) <> Text.pack " \8212 ") (Foldable.toList (ChoosePawprints.pawprints cp))
  _ -> repeat (Text.pack "\8226 ")

-- | The symbols a mode adds, when adding mana is all it does and it names no
-- target.
manaMode :: Mode.Mode Card.Card Continuous.Ability -> Maybe Text.Text
manaMode m =
  let addition e = case e of
        Effect.AddMana a
          | ManaAddition.player a == PlayerRef.Relative PlayerRelation.You,
            ManaAddition.retention a == ManaRetention.Ordinary,
            Maybe.isNothing (ManaAddition.restriction a),
            Maybe.isNothing (ManaAddition.rider a),
            Maybe.isNothing (ManaAddition.whenSpent a),
            [(Predicate.Symbols symbols, _)] <- Player.added (ManaAddition.production a) (ManaAddition.count a) ->
              Just (Predicate.MkPredicate Nothing (Text.pack "add " <> symbols) [] [] (Just (Predicate.Symbols symbols)) False)
        _ -> Nothing
   in case (Foldable.toList (Mode.clauses m), Map.null (Mode.targetSlots m)) of
        ([c], True)
          | c == (unridden c) {Clause.effects = Clause.effects c},
            Just ps <- traverse addition (Foldable.toList (Clause.effects c)),
            [Predicate.MkPredicate {Predicate.mana = Just (Predicate.Symbols symbols)}] <- Foldable.foldr addedTogether [] ps ->
              Just symbols
        _ -> Nothing

-- | A mode whose first instruction adds mana and which does more after it,
-- split there: the symbols that instruction adds, and the mode without it.
manaThen :: Mode.Mode Card.Card Continuous.Ability -> Maybe (Text.Text, Mode.Mode Card.Card Continuous.Ability)
manaThen m = case Seq.viewl (Mode.clauses m) of
  c :< cs
    | e :< es <- Seq.viewl (Clause.effects c),
      Just symbols <- manaMode m {Mode.clauses = Seq.singleton c {Clause.effects = Seq.singleton e}} ->
        let rest = if Seq.null es then cs else c {Clause.effects = es} <| cs
         in if Seq.null rest then Nothing else Just (symbols, m {Mode.clauses = rest})
  _ -> Nothing

-- | The clause with every rider dropped: mandatory and ungated.
unridden :: Clause.Clause card ability -> Clause.Clause card ability
unridden c = c {Clause.ifTaken = Nothing, Clause.condition = Nothing, Clause.orElse = Nothing, Clause.optionality = Optionality.Mandatory, Clause.payGate = Nothing, Clause.simultaneous = False}

-- | A mode's sentences, each of its target slots named exactly once (CR
-- 601.2c): a slot named twice, or never, means the text is not the mode's.
-- A spell's sentences are separated as the context's breaks allow.
mode :: Target.Context -> Mode.Mode Card.Card Continuous.Ability -> [Text.Text]
mode context printed =
  let m = printed {Mode.clauses = decidedOnce (Mode.clauses printed)}
      inner = context {Target.slots = Mode.targetSlots m}
      clauses' = zip (fmap ClauseIndex.MkClauseIndex [0 ..]) (Foldable.toList (Mode.clauses m))
      named' = do
        rendered <- steps inner clauses'
        Monad.guard (List.sort (Foldable.concatMap snd rendered) == Map.keys (Mode.targetSlots m))
        case fmap fst rendered of
          [] -> [Text.empty]
          first : rest -> Foldable.foldlM (followedBy context) first rest
      -- A mode's one player or creature target that its first instruction,
      -- unconditioned, does not read is announced first, and "the chosen
      -- player" or "that creature" after (Haunt the Network, Grave Strength).
      -- Free: so announced, or named where an instruction reads it. Several
      -- placements at once may follow the announcement even as the first
      -- instruction (Scavenged Brawler).
      chosen = do
        Monad.guard (Map.size (Mode.targetSlots m) == 1)
        (s, slot) <- Map.toList (Mode.targetSlots m)
        (_, c) <- take 1 clauses'
        e <- Maybe.maybeToList (Seq.lookup 0 (Clause.effects c))
        -- The first instruction must render without the slot: one that renders
        -- nothing names no slot only by failing (Archon of Cruelty's "target
        -- opponent sacrifices ...").
        let alone = clause inner c {Clause.effects = Seq.singleton e}
        refer <- Maybe.maybeToList (lookup (TargetSlot.pool slot) [(Pool.Players, Text.pack "the chosen player"), (Pool.Creatures, Text.pack "that creature")])
        let several = case e of
              Effect.PutCounters p -> not (Foldable.null (PutCounters.also p))
              _ -> False
        Monad.guard (c == unridden c && not (Foldable.null alone) && (several || Foldable.notElem s (Foldable.concatMap snd alone)))
        announced <- Target.target inner s
        rendered <- steps inner {Target.bound = Map.insert s refer (Target.bound inner)} clauses'
        Monad.guard (Foldable.all (Foldable.null . snd) rendered && Foldable.any (Text.isInfixOf refer . fst) rendered)
        (first, rest) <- Maybe.maybeToList (List.uncons (fmap fst rendered))
        body <- Foldable.foldlM (followedBy context) first rest
        separator <- Target.breaks context
        [Prose.sentence (Text.pack "choose " <> Target.wording announced) <> separator <> body]
      -- CR 701.15a: a goad that is all the mode does. One beside another
      -- instruction is not spelled out here.
      goading = do
        [(_, c)] <- [clauses']
        Monad.guard (c == unridden c)
        [Effect.Goad (ObjectRef.InSlot s) Nothing] <- [Foldable.toList (Clause.effects c)]
        Monad.guard (Map.keys (Mode.targetSlots m) == [s])
        Prose.sentence . (Text.pack "goad " <>) . Target.wording <$> Target.target inner s
   in named' <> chosen <> goading

-- | A count bound ahead of the clauses gated on it, so that no clause can
-- change it for the next (CR 608.2h), read in their gates themselves: "instead"
-- prints no counting of its own (Rancid Earth, Glimmer Seeker). Only where each
-- of the two gates is one comparison of it and no clause names another by its
-- place.
decidedOnce :: Seq.Seq (Clause.Clause Card.Card Continuous.Ability) -> Seq.Seq (Clause.Clause Card.Card Continuous.Ability)
decidedOnce clauses =
  let reading slot quantity x = case Clause.condition x of
        Just (Condition.Compares compares)
          | Compares.measured compares == Quantity.InSlot slot -> Just x {Clause.condition = Just (Condition.Compares compares {Compares.measured = quantity})}
        _ -> Nothing
   in case Foldable.toList clauses of
        bound : c : d : rest
          | [Effect.BindAmount (BindAmount.MkBindAmount quantity slot)] <- Foldable.toList (Clause.effects bound),
            bound == unridden bound,
            Foldable.all (\x -> Maybe.isNothing (Clause.ifTaken x) && Maybe.isNothing (Clause.orElse x)) (c : d : rest),
            Just c' <- reading slot quantity c,
            Just d' <- reading slot quantity d ->
              Seq.fromList (c' : d' : rest)
        _ -> clauses

-- | Whether two gates are a count at most N and the same count at least N + 1,
-- in either order: "If you have 5 or less life, create five of those tokens
-- instead" follows the clause gated on six or more (Gather the Townsfolk).
complementary :: Maybe Condition.Condition -> Maybe Condition.Condition -> Bool
complementary a b = case (a, b) of
  (Just (Condition.Compares (Compares.MkCompares measured Comparison.AtMost (Quantity.Literal below))), Just (Condition.Compares (Compares.MkCompares measured' Comparison.AtLeast (Quantity.Literal above)))) -> measured == measured' && above == below + 1
  (Just (Condition.Compares (Compares.MkCompares measured Comparison.AtLeast (Quantity.Literal above))), Just (Condition.Compares (Compares.MkCompares measured' Comparison.AtMost (Quantity.Literal below)))) -> measured == measured' && above == below + 1
  _ -> False

-- | A mode's clauses as the steps its text takes, each with the slots it names.
-- A clause hanging off the one before it reads with it (CR 608.2c; Tweeze,
-- Pillaging Horde), and a pair of which you choose one (CR 608.2d) as "You may
-- tap or untap target permanent." (Twiddle). A pair gated on a count at most N
-- and at least N + 1 reads as the first, then "If ..., ... instead." (Leafkin
-- Druid), "... instead if ...." (Take the Fall) or "If ..., instead ...."
-- (Toxic Stench).
steps :: Target.Context -> [(ClauseIndex.ClauseIndex, Clause.Clause Card.Card Continuous.Ability)] -> [[(Text.Text, [SlotName.SlotName])]]
steps context cs = case cs of
  [] -> [[]]
  -- Protection granted from one quality per condition, one sentence: "creatures
  -- you control gain protection from white if you control a Plains, from blue
  -- if you control an Island, ... and from green if you control a Forest."
  -- (Dominaria's Judgment). Only so: worded apart, the run's wordings multiply.
  _
    | (run@(_ : _ : _), rest) <- protectionRun cs -> do
        step <- gatedProtections context (fmap snd run)
        fmap (step :) (steps (noted context (fmap snd run)) rest)
  (_, c) : (_, d) : rest
    | complementary (Clause.condition c) (Clause.condition d) -> do
        (first, ms) <- clause context c {Clause.condition = Nothing}
        -- The second replaces the first, so its pump is not "an additional"
        -- one (You're Not Alone).
        let replacing = (noted context [c]) {Target.pumped = Target.pumped context}
            led = do
              (body, ns) <- clause replacing d
              body' <- closingFirst body (Text.pack " instead.")
              [(body', ns)]
            -- Free: "instead if" and the condition trail the instructions
            -- (Take the Fall), or "instead" opens them after the condition
            -- (Toxic Stench).
            gated = do
              gate <- Foldable.toList (Clause.condition d)
              (words', itself) <- condition replacing gate
              -- Free: an ability word heads it (Join the Dead's descend 4).
              word <- Trigger.abilityWord words'
              (body, ns) <- clause (if itself then replacing {Target.self = Text.pack "it"} else replacing) d {Clause.condition = Nothing}
              let trailed = closingFirst body (Text.pack " instead if " <> words' <> Text.pack ".")
              fmap (\t -> (word <> t, ns)) trailed <> [(word <> Text.pack "If " <> words' <> Text.pack ", instead " <> lowered replacing body, ns)]
        second <- led <> gated
        fmap ([(first, ms), second] <>) (steps (noted context [c, d]) rest)
  -- A number up to the amount the trigger names, paid for one unit at a time
  -- and then drawn: "you may pay {X}, where X is less than or equal to the
  -- amount of life you gained. If you do, draw X cards." (Well of Lost
  -- Dreams). The amount is life only where a gain triggers it.
  (_, c) : (_, d) : rest
    | [Effect.ChooseNumber n] <- Foldable.toList (Clause.effects c),
      ChooseNumber.upTo n == Just (Quantity.InSlot Target.thatMuchSlot),
      ChooseNumber.least n == 0,
      ChooseNumber.chooser n == PlayerRef.Relative PlayerRelation.You,
      ChooseNumber.selection n == CardSelection.ByChoice,
      c == unridden c,
      Just g <- Clause.payGate d,
      PayGate.perEach g == Just (Quantity.InSlot (ChooseNumber.slot n)),
      PayGate.payer g == PlayerRef.InSlot Target.youSlot,
      PayGate.branch g == PayBranch.IfPaid Nothing,
      Optionality.Mandatory <- Clause.optionality d,
      [Effect.Draw w] <- Foldable.toList (Clause.effects d),
      Draw.quantity w == Quantity.InSlot (ChooseNumber.slot n),
      Draw.player w == PlayerRef.Relative PlayerRelation.You,
      d == (unridden d) {Clause.payGate = Clause.payGate d} -> do
        (second, _) <- Cost.paymentChoice (Target.self context) (Target.keyword context) (CostChoice.unwrap (PayGate.cost g))
        Monad.guard (second == Text.pack "pay {1}")
        fmap ((Text.pack "You may pay {X}, where X is less than or equal to the amount of life you gained. If you do, draw X cards.", []) :) (steps (noted context [c, d]) rest)
  (i, c) : (j, d) : rest
    | Clause.ifTaken d == Just (IfTaken.AnyTaken (NonEmpty.singleton i)) -> do
        (first, ms) <- clause context c
        -- Free: the sacrificed source names itself again after "If you do,"
        -- (Flame-Kin War Scout's "this creature deals 4 damage to that
        -- creature").
        let afterIt = noted context [c]
        (body, ns) <- clause afterIt d {Clause.ifTaken = Nothing} <> clause afterIt {Target.earlier = filter (/= ObjectRef.InSlot Target.selfSlot) (Target.earlier afterIt)} d {Clause.ifTaken = Nothing}
        let low = lowered context body
            -- Free: another player's action reads "If the player does, they
            -- draw a card." (Skullknocker Ogre), or "If the player does, untap
            -- that creature." (Apathy).
            theirs = case Clause.optionality c of
              Optionality.Optional (PlayerRef.Relative PlayerRelation.You) _ -> False
              Optionality.Optional _ _ -> True
              Optionality.Mandatory -> False
            readings =
              (Text.pack " If you do, ", low) : ((Text.pack " If the player does, ", low) <$ Monad.guard theirs) <> (Monad.guard (Text.isInfixOf (Text.pack "that player draws") low) *> [(Text.pack " If the player does, ", Text.Extra.replace ('t' :| "hat player draws") (Text.pack "they draw") low)])
        (opening, text) <- readings
        fmap ((first <> opening <> text, ms <> ns) :) (steps (noted context [c, d]) rest)
    | Clause.ifTaken d == Just (IfTaken.NoneTaken (NonEmpty.singleton i)),
      Optionality.Optional (PlayerRef.Relative PlayerRelation.You) _ <- Clause.optionality c,
      c == (unridden c) {Clause.optionality = Clause.optionality c},
      d == (unridden d) {Clause.ifTaken = Clause.ifTaken d} -> do
        p <- predicate context c
        q <- predicate context d
        Monad.guard (maybe True ((== Text.pack "you") . Target.wording) (Predicate.subject p) && Foldable.null (Predicate.after q) && Maybe.isNothing (Predicate.mana q))
        let step = (Prose.sentence ((if Predicate.implied q then Predicate.verb q else clauseText q) <> Text.pack " unless you " <> Predicate.verb p), allMentions q <> Predicate.mentions p)
        fmap (step :) (steps (noted context [c, d]) rest)
    | Just o <- Clause.orElse c,
      Just o' <- Clause.orElse d,
      OrElse.siblings o == Set.singleton j,
      OrElse.chooser o == PlayerRef.Relative PlayerRelation.You,
      not (OrElse.villainous o),
      OrElse.selection o == CardSelection.ByChoice,
      OrElse.count o == 1,
      not (OrElse.drafted o),
      Maybe.isNothing (OrElse.forEach o),
      o' == o {OrElse.siblings = Set.singleton i},
      Clause.optionality c == Clause.optionality d,
      c == (unridden c) {Clause.optionality = Clause.optionality c, Clause.orElse = Clause.orElse c},
      d == (unridden d) {Clause.optionality = Clause.optionality d, Clause.orElse = Clause.orElse d} -> do
        p <- predicate context c
        q <- predicate context d
        let (one, object) = Text.Extra.breakOn (Text.pack " ") (Predicate.verb p)
            (other, object') = Text.Extra.breakOn (Text.pack " ") (Predicate.verb q)
        Monad.guard (Maybe.isNothing (Predicate.subject p) && Maybe.isNothing (Predicate.subject q) && object == object' && Predicate.mentions p == Predicate.mentions q && Foldable.null (Predicate.after p) && Foldable.null (Predicate.after q))
        let either' = one <> Text.pack " or " <> other <> object
        text <- case Clause.optionality c of
          Optionality.Mandatory -> [Prose.sentence either']
          Optionality.Optional (PlayerRef.Relative PlayerRelation.You) _ -> [Prose.sentence (Text.pack "you may " <> either')]
          _ -> []
        later <- steps (noted context [c, d]) rest
        -- Free: a second such choice follows the first after ", then"
        -- (Hidden Strings), one sentence where each alone is one.
        let tapped = Text.pack "You may tap or untap "
            chained = case later of
              (next, ns) : more
                | Text.isPrefixOf tapped text,
                  Text.isPrefixOf tapped next,
                  Just opening <- Text.stripSuffix (Text.pack ".") text ->
                    (opening <> Text.pack ", then " <> Prose.decapitalise next, Predicate.mentions p <> ns) : more
              _ -> (text, Predicate.mentions p) : later
        pure chained
  -- One sentence for a reveal's cards split in two (Chromescale Drake).
  (_, c) : (_, d) : rest
    | [Effect.MoveToZone m1] <- Foldable.toList (Clause.effects c),
      [Effect.MoveToZone m2] <- Foldable.toList (Clause.effects d),
      c == unridden c,
      d == unridden d,
      not (Foldable.null (Object.revealedSplit context m1 m2)) -> do
        text <- Object.revealedSplit context m1 m2
        fmap ((text, []) :) (steps (noted context [c, d]) rest)
  -- Free: one clause after another in a sentence, as ", then" (Angel of Glory's
  -- Rise), or in a sentence of its own.
  (_, c) : (j, d) : rest
    | c == unridden c,
      d == unridden d,
      not (Foldable.null (Clause.effects c)),
      not (Foldable.null (Clause.effects d)) ->
        ( do
            step <- clause context c
            fmap (step :) (steps (noted context [c]) ((j, d) : rest))
        )
          <> ( do
                 (first, ms) <- clause context c
                 (second, ns) <- clause (noted context [c]) d
                 opening <- Foldable.toList (Text.stripSuffix (Text.pack ".") first)
                 fmap ((opening <> Text.pack ", then " <> Prose.decapitalise second, ms <> ns) :) (steps (noted context [c, d]) rest)
             )
  (_, c) : rest -> do
    step <- clause context c
    fmap (step :) (steps (noted context [c]) rest)

-- | The longest run of clauses the first of which, gated on a condition, only
-- grants protection, each of the rest the same but for its condition and
-- the protection's quality ('protectionGrant').
protectionRun :: (Eq card, Eq ability) => [(ClauseIndex.ClauseIndex, Clause.Clause card ability)] -> ([(ClauseIndex.ClauseIndex, Clause.Clause card ability)], [(ClauseIndex.ClauseIndex, Clause.Clause card ability)])
protectionRun cs = case cs of
  (_, c) : _
    | Just (quality, _) <- protectionGrant c ->
        let ungated d = fmap (\(_, granting) -> granting quality) (protectionGrant d)
         in span ((== ungated c) . ungated . snd) cs
  _ -> ([], cs)

-- | A clause gated on a condition whose one instruction, riders aside, grants
-- protection (CR 702.16a): its quality, and the clause ungated granting
-- protection from another.
protectionGrant :: (Eq card, Eq ability) => Clause.Clause card ability -> Maybe (Filter.Type.Filter Keyword.Type.Keyword, Filter.Type.Filter Keyword.Type.Keyword -> Clause.Clause card ability)
protectionGrant c = case (Clause.condition c, Foldable.toList (Clause.effects c)) of
  (Just _, [Effect.ModifyTarget m])
    | Modification.GainKeyword (Keyword.Type.Protection p) <- ModifyTarget.modification m,
      c == (unridden c) {Clause.condition = Clause.condition c} ->
        let granting q = (unridden c) {Clause.effects = Seq.singleton (Effect.ModifyTarget m {ModifyTarget.modification = Modification.GainKeyword (Keyword.Type.Protection p {Protection.quality = q})})}
         in Just (Protection.quality p, granting)
  _ -> Nothing

-- | A 'protectionRun' as one sentence: the first clause's instructions, its
-- protection closing them, each quality listed with the condition it waits on,
-- each in its first wording.
gatedProtections :: Target.Context -> [Clause.Clause Card.Card Continuous.Ability] -> [(Text.Text, [SlotName.SlotName])]
gatedProtections context run = do
  grants <- Maybe.maybeToList (traverse protectionGrant run)
  (first, granting) <- take 1 grants
  (body, ms) <- clause context (granting first)
  firstWord <- take 1 (Keyword.Oracle.quality (Target.self context) first)
  let from = Text.pack "protection from "
  opening <- Foldable.toList (Text.stripSuffix (from <> firstWord <> Text.pack ".") body)
  Monad.guard (not (Text.isInfixOf from opening))
  listed <-
    traverse
      ( \(c, (quality, _)) -> do
          gate <- Foldable.toList (Clause.condition c)
          (words', False) <- take 1 (condition context gate)
          word <- take 1 (Keyword.Oracle.quality (Target.self context) quality)
          [word <> Text.pack " if " <> words']
      )
      (zip run grants)
  case listed of
    [] -> []
    head' : tail' -> [(opening <> from <> Prose.listing "and" (head' : fmap (Text.pack "from " <>) tail') <> Text.pack ".", ms)]

-- | Instructions' sentences with closing words ending the first of them, the
-- instruction they modify (CR 608.2c): "destroy that creature instead. It
-- can't be regenerated." (Toxic Stench). A first sentence holding a quotation
-- is not spelled out here.
closingFirst :: Text.Text -> Text.Text -> [Text.Text]
closingFirst body closing = case Text.breakOn (Text.pack ". ") body of
  (first, rest)
    | Text.null rest -> fmap (<> closing) (Foldable.toList (Text.stripSuffix (Text.pack ".") body))
    | Text.any (== '"') first -> []
    | otherwise -> [first <> closing <> Text.drop 1 rest]

-- | The context once these clauses have named their objects.
noted :: Target.Context -> [Clause.Clause Card.Card ability] -> Target.Context
noted context = noting context . Foldable.concatMap (Foldable.toList . Clause.effects)

-- | A clause's one instruction, its riders aside.
predicate :: Target.Context -> Clause.Clause Card.Card Continuous.Ability -> [Predicate.Predicate]
predicate context c = do
  predicates <- instructions context (Foldable.toList (Clause.effects c))
  case Foldable.foldr addedTogether [] predicates of
    [p] -> [p]
    _ -> []

-- | A sentence as it reads after a word that opens it ("If you do, draw a
-- card."), the card's name left capitalised.
lowered :: Target.Context -> Text.Text -> Text.Text
lowered context text
  | Target.self context /= Text.pack "it" && Text.isPrefixOf (Target.self context) text = text
  | otherwise = Prose.decapitalise text

-- | A clause's sentences and the slots they name: its instructions, "you may"
-- and the one instruction you may follow (CR 603.5), its instructions with a
-- cost paid on resolution (CR 118.12), "If [condition], [instructions].",
-- "[Instructions] if [condition]." or "[Instructions] unless [complement]."
-- (CR 608.2c). A clause gated by an "if you do" reads with its neighbour
-- ('steps'), and a "may" another player decides or one over more than one
-- instruction is not spelled out here.
clause :: Target.Context -> Clause.Clause Card.Card Continuous.Ability -> [(Text.Text, [SlotName.SlotName])]
clause context c
  | Maybe.isJust (Clause.ifTaken c) || Maybe.isJust (Clause.orElse c) = []
  | Just gate <- Clause.condition c = do
      (plain, itself) <- condition context gate
      -- Free: a plural instant-or-sorcery count reads "and/or", and an
      -- ability word may head the sentence (Calculated Dismissal's spell
      -- mastery).
      words' <- ListUtils.nubOrd [plain, Text.Extra.replace ('i' :| "nstant or sorcery cards") (Text.pack "instant and/or sorcery cards") plain]
      word <- Trigger.abilityWord words'
      -- Free: a source the sentences before called "it" is named again
      -- after a condition about something else (Charging Hooligan).
      let again = ObjectRef.InSlot Target.selfSlot
      renamed <-
        if itself
          then [context {Target.self = Text.pack "it"}]
          else
            context : (Monad.guard (Target.self context == Text.pack "it" || Foldable.elem again (Target.earlier context)) *> [context {Target.self = Target.ownName context, Target.earlier = filter (/= again) (Target.earlier context)}])
      (body, ms) <- clause renamed c {Clause.condition = Nothing}
      -- Free: "also" before instructions that add to the ones before them
      -- (Dark Dabbling).
      -- "also" may follow a subject the sentences before called "it" (Goblin
      -- Barrage's "it also deals 4 damage").
      opened <-
        [lowered context body, Text.pack "also " <> lowered context body] <> do
          Just rest <- [Text.stripPrefix (Text.pack "it ") (lowered context body)]
          pure (Text.pack "it also " <> rest)
      -- Free: the condition trails the instructions instead (Old-Growth
      -- Educator's "put two +1/+1 counters on it if you gained life this
      -- turn"), and an ability word then heads the sentence (Swirling
      -- Sandstorm's threshold).
      let trailed = fmap (\t -> (word <> t, ms)) (closingFirst body (Text.pack " if " <> words' <> Text.pack "."))
      -- Free: "Then if" after the instructions before it (Tend the Sprigs).
      let thenIf = Monad.guard (Text.null word) *> [(Text.pack "Then if " <> words' <> Text.pack ", " <> opened, ms)]
      -- Free: "unless" and the complement trail the instructions instead (The
      -- Spot's Portal's "You lose 2 life unless you control a Villain"), and
      -- "they control" where the instructions close on that player (Furnace
      -- Punisher).
      let unlessed =
            do
              Monad.guard (Text.null word)
              held <- foldMap pure (Trigger.unless gate)
              (complement, False) <- condition context held
              complement' <-
                complement : fmap (\rest -> Text.pack "they control " <> rest) (filter (\_ -> Text.isSuffixOf (Text.pack " that player") (Text.dropWhileEnd (== '.') (fst (Text.breakOn (Text.pack ". ") body)))) (Maybe.maybeToList (Text.stripPrefix (Text.pack "that player controls ") complement)))
              unlessed' <- closingFirst body (Text.pack " unless " <> complement' <> Text.pack ".")
              pure (unlessed', ms)
      (word <> Text.pack "If " <> words' <> Text.pack ", " <> opened, ms) : trailed <> thenIf <> unlessed
  | otherwise =
      perColor context c <> do
        -- Free: after a payment that called the source "it", the instruction it
        -- gates names the source again (Furnace Scamp's "you may sacrifice it.
        -- If you do, this creature deals 3 damage to that player.").
        named <- context : (Monad.guard (Target.self context == Text.pack "it" && Maybe.isJust (Clause.payGate c)) *> [context {Target.self = Target.ownName context}])
        predicates <- instructions named (Foldable.toList (Clause.effects c))
        case (Clause.payGate c, Clause.optionality c, Foldable.foldr addedTogether [] predicates) of
          (Just g, Optionality.Mandatory, together) -> paid context False g together
          -- The "may" of the instruction the payment gates, asked after it
          -- (CR 118.12a): Wandering Archaic's "If they don't, you may copy that
          -- spell", Complicate's "you may counter target spell unless".
          (Just g, Optionality.Optional (PlayerRef.Relative PlayerRelation.You) _, together) -> paid context True g together
          (Nothing, Optionality.Mandatory, together) -> joined context together
          -- A continuous change names its objects, never "you", so its
          -- duration-first reading is no imperative to follow "you may"
          -- (Blightcaster's "you may have target creature get -2/-2").
          (Nothing, Optionality.Optional (PlayerRef.Relative PlayerRelation.You) _, [p])
            | maybe True ((== Text.pack "you") . Target.wording) (Predicate.subject p),
              not (Foldable.any (Maybe.isJust . modifyTarget) (Clause.effects c)) ->
                [(Prose.sentence (Text.pack "you may " <> Predicate.verb p) <> trailing p, Predicate.mentions p)]
          -- The "may" of another player, whose own instruction it is: "that
          -- spell's controller may draw a card" (Vex).
          (Nothing, Optionality.Optional chooser _, [p])
            | Just who <- Predicate.subject p,
              Just base <- baseForm (Predicate.verb p),
              Foldable.any (\(decider, person) -> person == Target.Third && Target.wording decider == Target.wording who) (Target.player context chooser) ->
                [(Prose.sentence (Target.wording who <> Text.pack " may " <> base) <> trailing p, allMentions p)]
          _ -> []

-- | The verb phrase of a third-person predicate with its verb in the base
-- form, after "may": "draws a card" reads "draw a card".
baseForm :: Text.Text -> Maybe Text.Text
baseForm phrase =
  let (verb, object) = Text.Extra.breakOn (Text.pack " ") phrase
      stem = do
        Just bare <- [Text.stripSuffix (Text.pack "s") verb]
        Monad.guard (not (Text.isSuffixOf (Text.pack "s") bare) && Text.length bare > 1)
        pure bare
   in fmap (<> object) (Maybe.listToMaybe stem)

-- | "For each color, [instruction]": one move over a slot per color (CR 105.1,
-- 608.2f), the slots alike but for the color their filters add (Rogues'
-- Gallery).
perColor :: Target.Context -> Clause.Clause Card.Card Continuous.Ability -> [(Text.Text, [SlotName.SlotName])]
perColor context c =
  let colorless (color, slot) = case TargetSlot.filter slot of
        Just (Filter.Type.And [base, Filter.Type.HasColor color']) | color' == color -> Just base
        _ -> Nothing
      slotNamed ref = case ref of
        ObjectRef.InSlot slot -> Just slot
        _ -> Nothing
   in do
        Monad.guard (Maybe.isNothing (Clause.payGate c) && Clause.optionality c == Optionality.Mandatory)
        [Effect.MoveToZone m] <- [Foldable.toList (Clause.effects c)]
        ObjectRef.AllOf refs <- [MoveToZone.ref m]
        s : others <- Maybe.maybeToList (traverse slotNamed (NonEmpty.toList refs))
        slots <- Maybe.maybeToList (traverse (\x -> Map.lookup x (Target.slots context)) (s : others))
        first <- take 1 slots
        bases <- Maybe.maybeToList (traverse colorless (zip Color.five slots))
        base <- take 1 bases
        Monad.guard (Foldable.length slots == Foldable.length Color.five && Foldable.all (== base) bases)
        Monad.guard (Foldable.all (\slot -> slot {TargetSlot.filter = Nothing} == first {TargetSlot.filter = Nothing}) slots)
        let context' = context {Target.slots = Map.insert s first {TargetSlot.filter = Just base} (Target.slots context)}
        predicates <- instructions context' [Effect.MoveToZone m {MoveToZone.ref = ObjectRef.InSlot s}]
        (text, ms) <- joined context' (Foldable.foldr addedTogether [] predicates)
        reference <- Target.object context' Target.All (ObjectRef.InSlot s)
        -- The color qualifies the noun, ahead of the zone it is found in.
        wording <- Maybe.maybeToList (NonEmpty.nonEmpty (Text.unpack (Target.wording reference)))
        let (noun, zone) = Text.Extra.breakOn (Text.pack " from ") (Target.wording reference)
            text' = Text.Extra.replace wording (noun <> Text.pack " of that color" <> zone) text
        Monad.guard (text' /= text)
        [(Text.pack "For each color, " <> lowered context text', ms <> others)]

-- | A condition a clause's instructions wait on, and whether its words name
-- the source, which the instructions then call "it": "this spell was kicked"
-- (CR 702.33d, Jilt), "this spell's prowl cost was paid" (CR 702.76a, Morsel
-- Theft), "it was a token" (Sunpearl Kirin), or any condition an intervening
-- "if" clause reads ('Trigger.condition'). A condition on a spell is about
-- the spell only in a spell's instructions, the ones this tool lets a paragraph
-- break ('Target.breaks').
condition :: Target.Context -> Condition.Condition -> [(Text.Text, Bool)]
condition context c =
  let spell = Foldable.elem (Text.pack "\n") (Target.breaks context)
      stated = fmap (\words' -> (words', False)) (Trigger.condition context c)
   in case c of
        Condition.Compares (Compares.MkCompares measured Comparison.AtLeast (Quantity.Literal 1)) -> case measured of
          Quantity.TimesPaid (KeywordDesignator.Printed (Just KeywordFamily.Kicker)) | spell -> [(Text.pack "this spell was kicked", True)]
          Quantity.CastUsing (KeywordDesignator.OfFamily f) | spell -> do
            name <- Keyword.Oracle.family f
            [(Text.pack "this spell's " <> name <> Text.pack " cost was paid", False)]
          Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot s Quantity.WasToken) -> do
            it <- Target.object context Target.All (ObjectRef.InSlot s)
            Monad.guard (Foldable.null (Target.mentions it) && Target.number it == Filter.Singular)
            [(Target.wording it <> Text.pack " was a token", False)]
          _ -> stated
        -- CR 705.2: an earlier instruction's flip, won or lost.
        Condition.Compares (Compares.MkCompares (Quantity.InSlot s) Comparison.Exactly (Quantity.Literal n))
          | Foldable.elem s (Target.flips context), n == 1 -> [(Text.pack "you win the flip", False)]
          | Foldable.elem s (Target.flips context), n == 0 -> [(Text.pack "you lose the flip", False)]
        _ -> stated

-- | Instructions with a cost paid on resolution (CR 118.12): "You may pay
-- {1}{U}. If you do, draw a card." (Merfolk Seer), "Counter target spell
-- unless its controller pays {3}." (Mana Leak, CR 118.12a), "unless any
-- player pays {2}" (Nakaya Shade). A choice of more than two costs, one offered
-- by an earlier clause or reckoned from an object's mana cost, one the payer
-- is not asked about, or one a team pays together, is not spelled out here, nor
-- is one paid in counters on the source, which is endure (CR 701.63a).
paid :: Target.Context -> Bool -> PayGate.PayGate -> [Predicate.Predicate] -> [(Text.Text, [SlotName.SlotName])]
paid context mayYou g predicates
  | Maybe.isJust (PayGate.basis g) || Maybe.isJust (PayGate.offeredAt g) || PayGate.obligation g /= PayObligation.Optional || PayGate.grouping g /= PayerGrouping.Severally = []
  | Foldable.any (Foldable.any (\c -> case c of CostComponent.PutCountersOnThis _ -> True; _ -> False) . Cost.Type.components) (CostChoice.unwrap (PayGate.cost g)) = []
  | otherwise = do
      (second, third) <- Cost.paymentChoice (Target.self context) (Target.keyword context) (CostChoice.unwrap (PayGate.cost g))
      (each', counted) <- case (PayGate.perEach g, PayGate.x g) of
        (Nothing, Just (GateX.Defined q)) | Text.isInfixOf (Text.pack "{X}") second -> do
          -- A defined {X} is spelled "where X is" or the card does not render:
          -- "pays {X}, where X is this creature's power" (Mausoleum Wanderer).
          a <- Target.amounts context q
          case Target.reading a of
            Target.EqualTo equal -> [(Text.pack ", where X is " <> equal, Target.names a)]
            _ -> []
        -- A chosen X's cap is not spelled out.
        (Nothing, Just (GateX.Chosen _ (Just _))) -> []
        (Nothing, _) -> [(Text.empty, [])]
        (Just q, _) -> do
          a <- Target.amounts context q
          case Target.reading a of
            Target.ForEach 1 what -> [(Text.pack " for each " <> what, Target.names a)]
            _ -> []
      case PayGate.branch g of
        PayBranch.IfPaid Nothing -> do
          Monad.guard (not mayYou)
          (_, person) <- Target.player context (PayGate.payer g)
          Monad.guard (person == Target.Second)
          -- Free: the imperative drops the subject, "If you do, draw a card.", or
          -- names it, "If you do, you draw a card." (Freyalise's Charm).
          (body, ms) <-
            joined context predicates <> do
              [p] <- [predicates]
              Monad.guard (Predicate.implied p)
              [(Prose.sentence (clauseText p) <> trailing p, allMentions p)]
          -- The source's own name keeps its capital (Furnace Scamp).
          let lowerOrName = if Target.self context == Text.pack "it" && Text.isPrefixOf (Target.ownName context) body then body else lowered context body
          [(Prose.sentence (Text.pack "you may " <> second <> each') <> Text.pack " If you do, " <> lowerOrName, ms <> counted)]
        branch -> do
          (who, person) <- case (branch, PayGate.payer g) of
            (PayBranch.IfNonePaid, PlayerRef.Relative PlayerRelation.AnyPlayer) -> [(Target.MkReference (Text.pack "any player") [] Filter.Singular [], Target.Third)]
            (PayBranch.IfNotPaid, payer) -> Target.player context payer
            _ -> []
          p <- case predicates of
            [p] | Foldable.null (Predicate.after p), Maybe.isNothing (Predicate.mana p) -> [p]
            _ -> []
          let pays = if person == Target.Third then third else second
              instruction
                | mayYou = Text.pack "you may " <> Predicate.verb p
                | Predicate.implied p = Predicate.verb p
                | otherwise = clauseText p
              payment' = Target.wording who <> Text.pack " " <> pays <> each'
          -- Free: "unless" after the instruction (Soul Strings) or before it
          -- (Rhystic Tutor), and "unless they" where the instruction opens with
          -- the payer (Painful Quandary) or closes on it (Soul Barrier); or
          -- the payer's "may" first, the instruction naming its subject after
          -- "If they don't" (Rakdos, Patron of Chaos). The "unless" forms
          -- carry the asker's "may" too (Complicate).
          let mentioned = allMentions p <> Target.mentions who <> counted
              unless' = do
                text <-
                  [instruction <> Text.pack " unless " <> payment', Text.pack "unless " <> payment' <> Text.pack ", " <> instruction]
                    <> (Monad.guard (Text.isPrefixOf (Target.wording who) instruction || Text.isSuffixOf (Target.wording who) instruction) *> [instruction <> Text.pack " unless they " <> second <> each'])
                    -- A payment closing on the source the instruction already
                    -- named calls it "it" (Magmatic Sprinter).
                    <> do
                      Monad.guard (Text.isInfixOf (Target.self context) instruction)
                      Just stem <- [Text.stripSuffix (Target.self context) pays]
                      pure (instruction <> Text.pack " unless " <> Target.wording who <> Text.pack " " <> stem <> Text.pack "it" <> each')
                [(Prose.sentence text, mentioned)]
              afterNo = if mayYou then instruction else clauseText p
              mayNot = do
                Monad.guard ((branch == PayBranch.IfNotPaid) && (person == Target.Third) && (not mayYou || maybe True ((== Text.pack "you") . Target.wording) (Predicate.subject p)))
                -- Gravestorm's "If that player doesn't" names the payer again.
                refusal <- [Text.pack " If they don't, ", Text.pack " If that player doesn't, "]
                -- The payer's own graveyard, not the asker's.
                payment'' <- [second, Text.replace (Text.pack " your ") (Text.pack " their ") second]
                pure (Prose.sentence (Target.wording who <> Text.pack " may " <> payment'' <> each') <> refusal <> afterNo <> Text.pack ".", mentioned)
          -- The asker's "may" reads first as asked: after the payment.
          if mayYou then mayNot <> unless' else unless' <> mayNot

-- | A clause's instructions as predicates, consecutive changes to the same
-- objects for the same duration as one: "gets +2/+2 and gains flying until
-- end of turn".
instructions :: Target.Context -> [Effect.Effect Card.Card Continuous.Ability] -> [[Predicate.Predicate]]
instructions context es = case es of
  [] -> [[]]
  -- Restricted mana added three or more times over, each with its wordings,
  -- multiplies past what the checks can read: not spelled out here (Castle
  -- Garenbrig's "Add six {G}").
  Effect.AddMana a : _
    | Maybe.isJust (ManaAddition.restriction a),
      Foldable.length (filter isRestrictedMana es) > 2 ->
        []
  e@(Effect.ModifyTarget m) : rest
    | Maybe.isNothing (ModifyTarget.each m) -> do
        let alike n = Maybe.isNothing (ModifyTarget.each n) && ModifyTarget.ref n == ModifyTarget.ref m && ModifyTarget.duration n == ModifyTarget.duration m
            (run, others) = span (maybe False alike . modifyTarget) rest
        let more = Maybe.mapMaybe (fmap ModifyTarget.modification . modifyTarget) run
        p <- modified context m more <> becoming context m more
        fmap (p :) (instructions (noting context (e : run)) others)
  -- One instruction's placements, on one object: "Put a +1/+1 counter and a
  -- trample counter on target creature" (Champion of Dusan); or on several,
  -- the verb shared: "put a +1/+1 counter on each creature you control and a
  -- loyalty counter on each planeswalker you control" (Brokers Ascendancy).
  e@(Effect.PutCounters p) : rest
    | not (Foldable.null (PutCounters.also p)) -> do
        Monad.guard (Maybe.isNothing (PutCounters.totalAtMost p) && Maybe.isNothing (PutCounters.putter p) && Foldable.all (Foldable.null . PutCountersPart.alternatives) (PutCounters.parts p))
        let parts = Foldable.toList (PutCounters.parts p)
            ref = PutCounters.ref p
        (items, mentioned) <-
          if Foldable.all ((== ref) . PutCountersPart.ref) parts
            then do
              on <- Target.object context Target.Each ref
              these <- traverse (\q -> Object.counters (Target.keyword context) (PutCountersPart.kind q) (PutCountersPart.quantity q)) parts
              pure (Prose.listing "and" these <> Text.pack " on " <> Target.wording on, Target.mentions on)
            else do
              -- Free: those on one object together (Arwen, Mortal Queen).
              let apart = fmap (NonEmpty.:| []) parts
                  grouped = NonEmpty.groupBy (\a b -> PutCountersPart.ref a == PutCountersPart.ref b) parts
              gs <- ListUtils.nubOrd [apart, grouped]
              fmap (Bifunctor.first (Prose.listing "and")) (placements context gs)
        fmap (Predicate.MkPredicate Nothing (Text.pack "put " <> items) [] mentioned Nothing False :) (instructions (noting context [e]) rest)
  -- Shields alike but for their recipients, as Oracle text puts them in one:
  -- "Prevent the next 1 damage that would be dealt to each creature and each
  -- player this turn" (Kitsune Palliator). Free: the pair together, or apart.
  e@(Effect.PreventNextDamage p) : next@(Effect.PreventNextDamage q) : rest
    | p {PreventNextDamage.ref = PreventNextDamage.ref q} == q ->
        let together = do
              pt <- Player.preventedAll context [p, q]
              fmap (pt :) (instructions (noting context [e, next]) rest)
            apart = do
              pe <- effect context e
              fmap (pe :) (instructions (noting context [e]) (next : rest))
         in together <> apart
  -- Objects an instruction binds for the ones after it to call "those": "Attacking
  -- creatures you control get +X/+0 until end of turn, ... Sacrifice those
  -- creatures at the beginning of the next end step." (Tears of Rage). Only a
  -- change to them follows the binding.
  Effect.BindObjects b : Effect.ModifyTarget m : rest
    | ModifyTarget.ref m == ObjectRef.InSlot (BindObjects.slot b) ->
        instructions context {Target.bound = Map.insert (BindObjects.slot b) (Text.pack "those creatures") (Target.bound context)} (Effect.ModifyTarget m {ModifyTarget.ref = BindObjects.objects b} : rest)
  -- A delayed trigger the instruction arms (CR 603.7), worded by the ability
  -- it names: "Sacrifice those creatures at the beginning of the next end step."
  e@(Effect.ArmDelayedTrigger a) : rest
    | ArmDelayedTrigger.onset a == Onset.Immediately,
      Maybe.isNothing (ArmDelayedTrigger.duration a),
      Maybe.isNothing (ArmDelayedTrigger.boon a),
      Just (GrantedAbility.Triggered t) <- ArmDelayedTrigger.ability a,
      TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))) <- TriggeredAbility.condition t -> do
        -- Of two instructions it would be said of the second alone.
        Monad.guard (Foldable.length (Foldable.concatMap (Foldable.concatMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes (TriggeredAbility.modal t))) == 1)
        stated <- modal context (TriggeredAbility.modal t)
        body <- Foldable.toList (Text.stripSuffix (Text.pack ".") stated)
        -- Free: the moment first (Teferi, Hero of Dominaria).
        said <- [Prose.decapitalise body <> Text.pack " at the beginning of the next end step", Text.pack "at the beginning of the next end step, " <> Prose.decapitalise body]
        let p = Predicate.MkPredicate Nothing said [] [] Nothing False
        fmap (p :) (instructions (noting context [e]) rest)
  -- A number bound for the move that follows it: "put a creature card with
  -- mana value equal to the number of charge counters on this artifact from
  -- your hand onto the battlefield" (Aether Vial). Free: the move alone, below.
  e@(Effect.BindAmount b) : next@(Effect.MoveToZone m) : rest
    | not (Foldable.null (Object.putFromHand context (Just (BindAmount.slot b, BindAmount.quantity b)) m)) -> do
        p <- Object.putFromHand context (Just (BindAmount.slot b, BindAmount.quantity b)) m
        fmap (p :) (instructions (noting context [e, next]) rest)
  -- A number bound for two or more instructions, each worded as counting it:
  -- "you draw X cards and you lose X life, where X is" (Champion of Dusk).
  Effect.BindAmount b : rest
    | Just counting <- SharedAmount.unbound b rest -> instructions context counting
  e : rest
    | Just refs <- returnOf context e -> do
        p <- Object.returned context refs
        fmap (p :) (instructions (noting context [e]) rest)
  e : rest -> do
    p <- effect context e
    fmap (p :) (instructions (noting context [e]) rest)

-- | Whether the instruction adds mana restricted in how it is spent.
isRestrictedMana :: Effect.Effect card ability -> Bool
isRestrictedMana e = case e of
  Effect.AddMana a -> Maybe.isJust (ManaAddition.restriction a)
  _ -> False

-- | The context once these instructions have named their objects.
noting :: Target.Context -> [Effect.Effect Card.Card ability] -> Target.Context
noting context es = context {Target.earlier = Target.earlier context <> Foldable.concatMap objectsOf es, Target.pumped = Target.pumped context <> Foldable.concatMap pumpedOf es, Target.flips = Target.flips context <> Foldable.concatMap flipsOf es, Target.made = Target.made context <> Foldable.concatMap madeOf es}

-- | The tokens an instruction creates: "Create two 1/1 white Human creature
-- tokens. ... create five of those tokens instead." (Gather the Townsfolk).
madeOf :: Effect.Effect Card.Card ability -> [Card.Card]
madeOf e = case e of
  Effect.Create c -> fmap CreatePart.card (NonEmpty.toList (Create.parts c))
  _ -> []

-- | The slot an instruction binds one coin flip of yours at, won or lost (CR
-- 705.2), if it is one: "Flip a coin. If you win the flip, ..."
flipsOf :: Effect.Effect card ability -> [SlotName.SlotName]
flipsOf e = case e of
  Effect.FlipCoin f
    | f == FlipCoin.MkFlipCoin {FlipCoin.count = FlipCoin.defaultCount, FlipCoin.reading = CoinReading.Wins, FlipCoin.slot = FlipCoin.slot f, FlipCoin.misses = Nothing, FlipCoin.flipper = FlipCoin.defaultFlipper, FlipCoin.each = Nothing} -> [FlipCoin.slot f]
  _ -> []

-- | The objects an instruction changes the power and toughness of: "Untap
-- target creature. It gets +2/+4" (Inspirit) names it again without one.
pumpedOf :: Effect.Effect card ability -> [ObjectRef.ObjectRef]
pumpedOf e = case e of
  Effect.ModifyTarget m | Modification.ModifyPowerToughness _ <- ModifyTarget.modification m -> [ModifyTarget.ref m]
  _ -> []

-- | The objects an instruction names, which a later one calls "it".
objectsOf :: Effect.Effect card ability -> [ObjectRef.ObjectRef]
objectsOf e = case e of
  Effect.ModifyTarget m -> [ModifyTarget.ref m]
  Effect.Destroy d -> [Destroy.ref d]
  Effect.Counter c -> [Counter.ref c]
  Effect.MoveToZone m -> [MoveToZone.ref m]
  Effect.PutCounters p -> fmap PutCountersPart.ref (Foldable.toList (PutCounters.parts p))
  Effect.Tap t -> [Tap.ref t]
  Effect.Untap t -> [Untap.ref t]
  Effect.GainControl g -> [GainControl.ref g]
  Effect.Sacrifice s -> [SacrificeEffect.ref s]
  Effect.DealDamage d -> maybe (fmap ObjectRef.InSlot (Maybe.maybeToList (DealDamage.dealer d))) pure (DealDamage.dealers d) <> fmap DamagePart.ref (Foldable.toList (DealDamage.parts d))
  Effect.PreventNextDamage p -> Maybe.maybeToList (PreventNextDamage.ref p)
  _ -> []

-- | The objects, if the instruction returns several targeted objects to their
-- owners' hands from the battlefield, as one action (CR 608.2f), and nothing
-- more.
returnOf :: Target.Context -> Effect.Effect card Continuous.Ability -> Maybe [ObjectRef.ObjectRef]
returnOf context e =
  let hosted = case e of
        Effect.MoveToZone m | ObjectRef.AllOf refs <- MoveToZone.ref m -> Foldable.elem (ObjectRef.EachMatching Filter.Type.IsHostOfSource) refs
        _ -> False
      targeted ref = case ref of
        ObjectRef.InSlot s -> case Map.lookup s (Target.slots context) of
          Just slot -> Foldable.elem (TargetSlot.pool slot) [Pool.Creatures, Pool.Permanents]
          Nothing -> s == Target.selfSlot && hosted
        -- Free: the Aura's host and the Aura itself (Disappear's "return enchanted
        -- creature and this Aura to their owners' hands").
        ObjectRef.EachMatching Filter.Type.IsHostOfSource -> True
        _ -> False
   in case e of
        Effect.MoveToZone m
          | MoveToZone.zone m == Zone.Hand,
            MoveToZone.riders m == EntryRiders.defaultValue,
            Maybe.isNothing (MoveToZone.duration m),
            Maybe.isNothing (MoveToZone.origin m),
            ObjectRef.AllOf refs <- MoveToZone.ref m,
            Foldable.all targeted refs ->
              Just (NonEmpty.toList refs)
        _ -> Nothing

-- | Each group of placements as "[counters] on [object]", each object named in the
-- context of those before it, and every object mentioned.
placements :: Target.Context -> [NonEmpty.NonEmpty PutCountersPart.PutCountersPart] -> [([Text.Text], [SlotName.SlotName])]
placements context ps = case ps of
  [] -> [([], [])]
  group : rest -> do
    let on = PutCountersPart.ref (NonEmpty.head group)
    ref <- Target.object context Target.Each on
    these <- traverse (\p -> Object.counters (Target.keyword context) (PutCountersPart.kind p) (PutCountersPart.quantity p)) (NonEmpty.toList group)
    (items, mentioned) <- placements context {Target.earlier = Target.earlier context <> [on]} rest
    pure (Prose.listing "and" these <> Text.pack " on " <> Target.wording ref : items, Target.mentions ref <> mentioned)

-- | The instruction's continuous effect, if it is one.
modifyTarget :: Effect.Effect card ability -> Maybe (ModifyTarget.ModifyTarget ability)
modifyTarget e = case e of
  Effect.ModifyTarget m -> Just m
  _ -> Nothing

-- | "[This object] becomes a 1/1 Blinkmoth artifact creature with flying until
-- end of turn. It's still a land." (Blinkmoth Nexus): the source made a
-- creature for a while (CR 611.2a), its power and toughness set (CR 613.4b)
-- and its subtype replaced or added. A land keeps its type apart ("It's still
-- a land."), a source of another type in the list ("This artifact becomes a
-- 2/2 Beast artifact creature", Darksteel Brute).
becoming :: Target.Context -> ModifyTarget.ModifyTarget Continuous.Ability -> [Modification.Modification Continuous.Ability] -> [Predicate.Predicate]
becoming context m more = do
  let mods = ModifyTarget.modification m : more
      added = Maybe.mapMaybe (\x -> case x of Modification.CardType ChangeMode.InAddition t -> Just t; _ -> Nothing) mods
      subtypes = Maybe.mapMaybe (\x -> case x of Modification.CreatureSubtype _ t -> Just t; _ -> Nothing) mods
      sizes = Maybe.mapMaybe (\x -> case x of Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just (Quantity.Literal p)) (Just (Quantity.Literal t))) -> Just (p, t); _ -> Nothing) mods
      keywords = Maybe.mapMaybe (\x -> case x of Modification.GainKeyword k -> Just k; _ -> Nothing) mods
  Monad.guard (Maybe.isNothing (ModifyTarget.each m) && ModifyTarget.ref m == ObjectRef.InSlot Target.selfSlot && Foldable.elem CardType.Creature added && Foldable.length mods == Foldable.length added + Foldable.length subtypes + Foldable.length sizes + Foldable.length keywords)
  -- Only a source that is nothing but artifact and land keeps its types in
  -- words; any other says "in addition to its other types".
  Monad.guard (Foldable.all (\t -> Foldable.elem t [CardType.Artifact, CardType.Land, CardType.Kindred]) (Target.types context))
  who <- Target.object context Target.Affected (ModifyTarget.ref m)
  (power, toughness) <- sizes
  gained <- traverse (Target.keyword context) keywords
  Just period <- Continuous.duration (ModifyTarget.duration m)
  let land = Foldable.elem CardType.Land (Target.types context) && Foldable.notElem CardType.Land added
      shown = List.sort (ListUtils.nubOrd (added <> filter (== CardType.Artifact) (Target.types context)))
      size = Text.pack (show power <> "/" <> show toughness)
      kinds = fmap Subtype.subtypeWord subtypes <> fmap (Filter.cardType Filter.Singular) shown
      with = if Foldable.null gained then Text.empty else Text.pack " with " <> Prose.listing "and" gained
      -- Free: the size after the types, as "base power and toughness" (Mimic).
      stated = Text.unwords (size : kinds)
      based = Text.unwords kinds <> Text.pack " with base power and toughness " <> size
  description <- stated : (Monad.guard (Foldable.null gained) *> [based])
  [ Predicate.MkPredicate
      (Just who)
      (Text.pack "becomes " <> Prose.article description <> Text.pack " " <> description <> with <> Text.pack " " <> period)
      (if land then [Text.pack "It's still a land."] else [])
      []
      Nothing
      False
    ]

-- | "[Objects] get(s) [change] [duration]": the change an instruction makes to
-- objects for a while (CR 611.2a), and the ones following it to the same
-- objects for the same while.
modified :: Target.Context -> ModifyTarget.ModifyTarget Continuous.Ability -> [Modification.Modification Continuous.Ability] -> [Predicate.Predicate]
modified context m more = do
  -- Free for a description: the objects together (Trumpet Blast's
  -- "attacking creatures get"), "all" of them (Telim'Tor's "all attacking
  -- creatures with flanking get") or each of them (Zhang He, Wei General's
  -- "each other creature you control gets").
  who <- case ModifyTarget.ref m of
    ref@(ObjectRef.EachMatching _) -> Target.object context Target.Affected ref <> Target.object context Target.All ref <> fmap (\r -> r {Target.number = Filter.Singular}) (Target.object context Target.Each ref)
    ref -> Target.object context Target.Affected ref
  let distributed = case ModifyTarget.ref m of
        ObjectRef.InSlot _ -> Target.number who == Filter.Plural
        _ -> False
  (change', defined) <-
    Continuous.modifications Continuous.Created (Target.number who) distributed context (ModifyTarget.modification m : more)
  -- Objects a change to power and toughness reaches again get "an
  -- additional" one: "That creature gets an additional +4/+4" (Wild Might).
  -- Free for some of the objects an earlier change reached: "Creatures that
  -- are green and/or white get an additional -2/-2" (Glistening Deluge), or
  -- "Citizens you control get an additional +1/+1" after "Creatures you
  -- control get" (Take to the Streets), a pump reaching only creatures (CR
  -- 208.3).
  let pumping = case ModifyTarget.modification m of
        Modification.ModifyPowerToughness _ -> True
        _ -> False
      again = pumping && Foldable.elem (ModifyTarget.ref m) (Target.pumped context)
      narrower = case ModifyTarget.ref m of
        ObjectRef.EachMatching f ->
          let within r = case r of
                ObjectRef.EachMatching g -> g /= f && Foldable.all (\x -> Foldable.elem x (Filter.Type.HasCardType CardType.Creature : conjuncts f)) (conjuncts g)
                _ -> False
           in pumping && Foldable.any within (Target.pumped context)
        _ -> False
      additional = (\(v, rest) -> v <> Text.pack " an additional" <> rest) (Text.Extra.breakOn (Text.pack " ") change')
      -- Some of the objects an earlier instruction changed "also" change:
      -- "White creatures you control also gain first strike" (Sanctified
      -- Charge), or all of them: "those creatures also gain vigilance"
      -- (Kytheon's Tactics), or the target it named: "that creature also
      -- gains trample" (Efflorescence). Free.
      conjuncts f = case f of
        Filter.Type.And fs -> fs
        _ -> [f]
      among = case ModifyTarget.ref m of
        ObjectRef.EachMatching f ->
          let within r = case r of
                ObjectRef.EachMatching g -> Foldable.all (\x -> Foldable.elem x (conjuncts f)) (conjuncts g)
                _ -> False
           in Foldable.any within (Target.earlier context)
        ref@(ObjectRef.InSlot _) -> Foldable.elem ref (Target.earlier context)
        _ -> False
  changed <-
    if again
      then [additional]
      else
        change' : (Monad.guard narrower *> [additional])
  change <- if among then [changed, Text.pack "also " <> changed] else [changed]
  lasting <- Continuous.duration (ModifyTarget.duration m)
  -- Free: a slot of any number of targets is chosen first and then changed one
  -- by one, "Choose any number of target creatures. Each of those creatures
  -- gains persist until end of turn." (Cauldron Haze).
  let chosenFirst = case Text.stripPrefix (Text.pack "any number of target ") (Target.wording who) of
        Just kinds | Target.number who == Filter.Plural -> do
          (single, singleDefined) <- Continuous.modifications Continuous.Created Filter.Singular distributed context (ModifyTarget.modification m : more)
          pure (Text.pack "choose " <> Target.wording who <> Text.pack ". each of those " <> kinds <> Text.pack " " <> single <> singleDefined)
        _ -> []
  -- Free: several targets an earlier instruction named are changed one by
  -- one, "Untap two target creatures. Each of them gets +1/+1 until end of
  -- turn." (Hope and Glory).
  let eachOfThem = case ModifyTarget.ref m of
        ref@(ObjectRef.InSlot _)
          | Foldable.elem ref (Target.earlier context),
            Target.number who == Filter.Plural -> do
              (single, singleDefined) <- Continuous.modifications Continuous.Created Filter.Singular distributed context (ModifyTarget.modification m : more)
              pure (Text.pack "each of them " <> single <> singleDefined)
        _ -> []
  case lasting of
    Nothing -> Predicate.MkPredicate (Just who) (change <> defined) [] [] Nothing False : fmap (\text -> Predicate.MkPredicate Nothing text [] (Target.mentions who) Nothing False) (chosenFirst <> eachOfThem)
    -- Free: the duration ends the sentence (Giant Growth) or opens it
    -- (Aspirant's Ascent), and a "for each" stands before it (Naya
    -- Charger) or after it (Ral's Staticaster).
    Just period ->
      [ Predicate.MkPredicate (Just who) (change <> Text.pack " " <> period <> defined) [] [] Nothing False,
        Predicate.MkPredicate Nothing (period <> Text.pack ", " <> Target.wording who <> Text.pack " " <> change <> defined) [] (Target.mentions who) Nothing False
      ]
        <> fmap (\text -> Predicate.MkPredicate Nothing (text <> Text.pack " " <> period) [] (Target.mentions who) Nothing False) (chosenFirst <> eachOfThem)
        <> (Monad.guard (Text.isPrefixOf (Text.pack " for each ") defined) *> [Predicate.MkPredicate (Just who) (change <> defined <> Text.pack " " <> period) [] [] Nothing False])

-- | One sentence and the next, as the context's breaks allow, or the next
-- opened by "Then", which leaves the card's name capitalised. Free: "Then"
-- (Return of the Nightstalkers) or not (Soul Shred).
followedBy :: Target.Context -> Text.Text -> Text.Text -> [Text.Text]
followedBy context text next =
  let named = Text.isPrefixOf (Target.self context) next
   in fmap (\separator -> text <> separator <> next) (Target.breaks context)
        <> [text <> Text.pack " Then " <> (if named then next else Prose.decapitalise next)]
        -- Free: an imperative after another player's instruction, joined by
        -- "and you" (Sword of Feast and Famine's "that player discards a card
        -- and you untap all lands you control").
        <> do
          Monad.guard (Text.isPrefixOf (Text.pack "That player ") text && not (Foldable.any (\opening -> Text.isPrefixOf (Text.pack opening) next) ["You ", "That ", "It ", "Then "]))
          Just body <- [Text.stripSuffix (Text.pack ".") text]
          Monad.guard (not (Text.isInfixOf (Text.pack ". ") body))
          [body <> Text.pack " and you " <> Prose.decapitalise next]
        -- Free: a "may" of you after an instruction of you, one sentence
        -- (Sword of Light and Shadow's "You gain 3 life and you may return").
        <> do
          Monad.guard (Text.isPrefixOf (Text.pack "You ") text && Text.isPrefixOf (Text.pack "You may ") next)
          Just body <- [Text.stripSuffix (Text.pack ".") text]
          [body <> Text.pack " and " <> Prose.decapitalise next]

-- | Mana added by consecutive instructions, as Oracle text adds it in one:
-- "Add {C}{C}." (Sol Ring).
addedTogether :: Predicate.Predicate -> [Predicate.Predicate] -> [Predicate.Predicate]
addedTogether p rest = case (Predicate.mana p, rest) of
  (Just (Predicate.Symbols a), q : others)
    | Just (Predicate.Symbols b) <- Predicate.mana q -> p {Predicate.verb = Text.pack "add " <> a <> b, Predicate.mana = Just (Predicate.Symbols (a <> b))} : others
  _ -> p : rest

-- | The instructions of one clause as Oracle text strings them: one sentence
-- with "and" or two sentences, broken as the context allows. An instruction
-- that adds mana, or that must be followed by a sentence of its own, ends its
-- sentence (Ancient Tomb). An imperative of "you" beside another instruction
-- keeps its "you" when joined to it by "and" (Bad Deal). When two share a
-- subject the second drops it. Three or more read one or two at a time (Frantic
-- Search), or, sharing one subject, as one series.
joined :: Target.Context -> [Predicate.Predicate] -> [(Text.Text, [SlotName.SlotName])]
joined context predicates = case predicates of
  -- Free for an amount of damage or life: "equal to" or an X defined after
  -- (Sanctum of Shattered Heights's "deals X damage to target creature or
  -- planeswalker, where X is the number of Shrines you control", Blight Pile's
  -- "loses X life, where X is").
  [p] ->
    let whereX =
          do
            Monad.guard (not (Predicate.implied p))
            (vx, e) <- equalToX (Predicate.verb p)
            Monad.guard (Text.isInfixOf (Text.pack " X damage to ") vx || Text.isSuffixOf (Text.pack " X life") vx)
            pure (Prose.sentence (clauseText p {Predicate.verb = vx} <> Text.pack ", where X is " <> e) <> trailing p, allMentions p)
        -- Free: a source's becoming something, its duration ahead (Xanthic
        -- Statue's "Until end of turn, this artifact becomes an 8/8 Golem
        -- artifact creature with trample.").
        durationAhead =
          do
            Monad.guard (Maybe.isJust (Predicate.subject p) && not (Predicate.implied p))
            Just rest <- [Text.stripPrefix (Text.pack "becomes ") (Predicate.verb p)]
            Just v <- [Text.stripSuffix (Text.pack " until end of turn") rest]
            pure (Prose.sentence (Text.pack "until end of turn, " <> clauseText p {Predicate.verb = Text.pack "becomes " <> v}) <> trailing p, allMentions p)
     in (sentences p, allMentions p) : (whereX <> durationAhead)
  -- Free: one subject's series, or one of imperatives (Pore Over the Pages's
  -- "Draw three cards, untap up to two lands, then discard a card."), whose
  -- last step alone keeps "then" (Faithful Mending's "You gain 2 life, draw two cards, then discard two
  -- cards.") or "and" (Demogorgon's Clutches's "discards two cards, mills two
  -- cards, and loses 2 life").
  p : rest@(_ : _ : _) ->
    let -- Free: three steps comma-spliced, the last opened by ", then" (Inspired
        -- Ultimatum's "Target player gains 5 life, Inspired Ultimatum deals 5
        -- damage to any target, then you draw five cards.").
        spliced =
          do
            Monad.guard (Foldable.null (Predicate.after p))
            [q, r] <- [rest]
            Monad.guard (Foldable.null (Predicate.after q))
            pure (Prose.sentence (clauseText p <> Text.pack ", " <> clauseText q <> Text.pack ", then " <> clauseText r) <> trailing r, allMentions p <> allMentions q <> allMentions r)
        apart = do
          (first, rest') <- [splitAt 1 predicates, splitAt 2 predicates]
          (text, ms) <- joined context first
          (next, ns) <- joined context rest'
          sentence' <- followedBy context text next <> thenJoined text next
          [(sentence', ms <> ns)]
        -- Free: one sentence, its second part opened by ", then" (Krydle of
        -- Baldur's Gate's "that player loses 1 life and mills a card, then you
        -- gain 1 life and scry 1").
        thenJoined text next =
          do
            Just body <- [Text.stripSuffix (Text.pack ".") text]
            Monad.guard (not (Text.isInfixOf (Text.pack ". ") body))
            pure (body <> Text.pack ", then " <> (if Text.isPrefixOf (Target.self context) next then next else Prose.decapitalise next))
        imperatives = Foldable.all (\q -> Predicate.implied q || Maybe.isNothing (Predicate.subject q)) predicates
        series = do
          Monad.guard (Foldable.all (sameSubject p) rest || imperatives)
          -- Free: an imperative series drops its "you" (Mascot Exhibition).
          opening <-
            clauseText p : (Monad.guard imperatives *> [Predicate.verb p])
          Just (middle, q) <- [List.unsnoc rest]
          Monad.guard (Foldable.all (Foldable.null . Predicate.after) (p : middle))
          Monad.guard (Foldable.all (Maybe.isNothing . Predicate.mana) predicates)
          (middle', q') <- (fmap Predicate.verb middle, Predicate.verb q) : sharedVerbElided (Predicate.verb p) (fmap Predicate.verb middle) (Predicate.verb q)
          last' <- [", then ", ", and "]
          -- Free: every step after the first opened by ", then" (Urza's Guilt's
          -- "Each player draws two cards, then discards three cards, then loses 4
          -- life."), the series' commas otherwise.
          separator <- [Text.pack ", ", Text.pack ", then "]
          Monad.guard (separator == Text.pack ", " || (last' == ", then " && not imperatives))
          pure (Prose.sentence (Text.intercalate separator (opening : middle') <> Text.pack last' <> q') <> trailing q, allMentions p <> foldMap Predicate.mentions rest)
        -- Free: a verb every step shares, said once (Mascot Exhibition's "Create
        -- a 2/1 ... token, a 3/2 ... token, and a 4/4 ... token.").
        sharedVerbElided vp vms vq =
          do
            let word = fst (Text.Extra.breakOn (Text.pack " ") vp) <> Text.pack " "
            Monad.guard (Foldable.all (Text.isPrefixOf word) (vq : vms))
            [(fmap (Text.drop (Text.length word)) vms, Text.drop (Text.length word) vq)]
     in ListUtils.nubOrd (apart <> series <> spliced)
  [p, q] ->
    let -- Free: the source, named, then called "it" as the next instruction's
        -- subject, which drops it (Penregon Strongbull's "This creature gets
        -- +1/+1 until end of turn and deals 1 damage to each opponent").
        sourceAgain =
          Monad.guard ((fmap Target.wording (Predicate.subject p) == Just (Target.self context)) && (fmap (\r -> (Target.wording r, Target.antecedents r)) (Predicate.subject q) == Just (Text.pack "it", []))) *> [(Prose.sentence (clauseText p <> Text.pack " and " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)]
        -- Free for one duration read twice: after each verb, above, or once ahead
        -- of both (Rookie Mistake).
        durationFirst =
          do
            Just vp <- [Text.stripSuffix (Text.pack " until end of turn") (Predicate.verb p)]
            Just vq <- [Text.stripSuffix (Text.pack " until end of turn") (Predicate.verb q)]
            pure (Prose.sentence (Text.pack "until end of turn, " <> clauseText p {Predicate.verb = vp} <> Text.pack " and " <> clauseText q {Predicate.verb = vq}) <> trailing q, allMentions p <> allMentions q)
        -- Free for one duration read twice: said once after both (Agrus Kos's
        -- "attacking red creatures get +2/+0 and attacking white creatures get
        -- +0/+2 until end of turn").
        durationLast =
          do
            Just vp <- [Text.stripSuffix (Text.pack " until end of turn") (Predicate.verb p)]
            Monad.guard (Text.isSuffixOf (Text.pack " until end of turn") (Predicate.verb q))
            Monad.guard (Maybe.isJust (Predicate.subject p) && Maybe.isJust (Predicate.subject q))
            pure (Prose.sentence (clauseText p {Predicate.verb = vp} <> Text.pack " and " <> clauseText q) <> trailing q, allMentions p <> allMentions q)
        -- Free: that duration ahead of both and one X defined once after them
        -- (Monoist Circuit-Feeder).
        durationFirstX =
          do
            let whereX = Text.pack ", where X is "
                defined v = do
                  let (before, rest) = Text.Extra.breakOn whereX v
                  Monad.guard (not (Text.null rest))
                  [(before, Text.drop (Text.length whereX) rest)]
            (wp, e) <- defined (Predicate.verb p)
            (wq, e') <- defined (Predicate.verb q)
            Monad.guard (e == e')
            Just vp <- [Text.stripSuffix (Text.pack " until end of turn") wp]
            Just vq <- [Text.stripSuffix (Text.pack " until end of turn") wq]
            pure (Prose.sentence (Text.pack "until end of turn, " <> clauseText p {Predicate.verb = vp} <> Text.pack " and " <> clauseText q {Predicate.verb = vq} <> whereX <> e) <> trailing q, allMentions p <> allMentions q)
        together = [(Prose.sentence (clauseText p <> Text.pack " and " <> clauseText q) <> trailing q, allMentions p <> allMentions q)]
        subjectlessThen = Monad.guard (Maybe.isNothing (Predicate.subject p)) *> [(Prose.sentence (clauseText p <> Text.pack ", then " <> clauseText q) <> trailing q, allMentions p <> allMentions q)]
        apart = fmap (\text -> (text, allMentions p <> allMentions q)) (followedBy context (sentences p) (sentences q))
        -- Free: after another player's sentence, an imperative of "you" keeps
        -- its "you" (Test of Conviction's "Target opponent draws a card. You
        -- draw two cards.").
        apartRestated = fmap (\text -> (text, allMentions p <> allMentions q)) (filter (\_ -> Maybe.isJust (Predicate.subject p) && not (Predicate.implied p) && Predicate.implied q) (followedBy context (sentences p) (Prose.sentence (clauseText q) <> trailing q)))
        -- Free: a series, whose last step alone keeps "then" (Curse-Marred
        -- Demon's "put it into your hand, shuffle, then discard a card at random").
        thenImperative = fmap (\first -> (Prose.sentence (first <> Text.pack ", then " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)) (filter (\_ -> Maybe.isNothing (Predicate.subject p) && Predicate.implied q) (clauseText p : serial (clauseText p)))
        -- Free: a stated subject's clause, then an imperative (Burning Prophet's
        -- "this creature gets +1/+0 until end of turn, then scry 1").
        statedThenImperative = Monad.guard (Maybe.isJust (Predicate.subject p) && not (Predicate.implied p) && Predicate.implied q) *> [(Prose.sentence (clauseText p <> Text.pack ", then " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)]
        serial t = do
          let (before, rest) = Text.Extra.breakOnEnd (Text.pack ", then ") t
          Monad.guard (not (Text.null before))
          [Text.dropEnd 5 before <> rest]
        -- Free: an imperative joined to the "you" of a stated clause (Izoni,
        -- Thousand-Eyed's "You gain 1 life and draw a card").
        statedAndImperative = Monad.guard ((fmap Target.wording (Predicate.subject p) == Just (Text.pack "you")) && not (Predicate.implied p) && Predicate.implied q) *> [(Prose.sentence (clauseText p <> Text.pack " and " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)]
        andImperative = Monad.guard (Maybe.isNothing (Predicate.subject p) && Predicate.implied q) *> [(Prose.sentence (clauseText p <> Text.pack " and " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)]
        -- Free: two amounts alike said once (Lifeblood Hydra's "you gain life
        -- and draw cards equal to its power").
        sharedAmount = do
          let split v = let (before, amount) = Text.Extra.breakOn (Text.pack " equal to ") v in (before, amount) <$ Monad.guard (not (Text.null amount))
              you r = fmap Target.wording (Predicate.subject r) == Just (Text.pack "you")
          Monad.guard (you p && (you q || Predicate.implied q))
          (gained, amount) <- split (Predicate.verb p)
          (drawn, amount') <- split (Predicate.verb q)
          Monad.guard (amount == amount')
          [(Prose.sentence (clauseText p {Predicate.verb = gained} <> Text.pack " and " <> drawn <> amount) <> trailing q, allMentions p <> Predicate.mentions q)]
        -- Free: an imperative joined to a stated subject (Vampire Gourmand).
        imperativeAnd = Monad.guard (Predicate.implied p && not (Predicate.implied q)) *> [(Prose.sentence (Predicate.verb p <> Text.pack " and " <> clauseText q) <> trailing q, allMentions p <> allMentions q)]
        -- Free: each opponent hit by the first sentence, named again by the
        -- second as "those players each" (Skull Rend's "deals 2 damage to each
        -- opponent. Those players each discard two cards at random.").
        thosePlayers =
          do
            Monad.guard (Foldable.null (Predicate.after p))
            Just s <- [Predicate.subject q]
            Monad.guard (Target.wording s == Text.pack "each opponent")
            Monad.guard (Text.isSuffixOf (Text.pack " each opponent") (Predicate.verb p))
            let (word, rest) = Text.Extra.breakOn (Text.pack " ") (Predicate.verb q)
            Just stem <- [Text.stripSuffix (Text.pack "s") word]
            pure (Prose.sentence (clauseText p) <> Text.pack " " <> Prose.sentence (Text.pack "those players each " <> stem <> rest) <> trailing q, allMentions p <> allMentions q)
        -- Free: an imperative followed by a stated subject after ", then" (Hire a
        -- Crew).
        imperativeThen = Monad.guard (Predicate.implied p && not (Predicate.implied q)) *> [(Prose.sentence (Predicate.verb p <> Text.pack ", then " <> clauseText q) <> trailing q, allMentions p <> allMentions q)]
        -- Free for one count read by two subjects: "equal to" each time, above,
        -- or one X defined once (Tendrils of Corruption's "deals X damage to
        -- target creature and you gain X life, where X is the number of Swamps
        -- you control").
        togetherX =
          do
            (vp, vq, e) <- sharedX
            pure (Prose.sentence (clauseText p {Predicate.verb = vp} <> Text.pack " and " <> clauseText q {Predicate.verb = vq} <> Text.pack ", where X is " <> e) <> trailing q, allMentions p <> allMentions q)
        sharedX =
          ListUtils.nubOrd
            ( do
                (vp, e) <- equalToX (Predicate.verb p)
                (vq, e') <- equalToX (Predicate.verb q)
                Monad.guard (e == e')
                pure (vp, vq, e)
            )
        -- Free: mana added after a stated "you" clause, as one sentence (Carnival
        -- of Souls's "you lose 1 life and add {B}").
        manaAfterYou = Monad.guard ((fmap Target.wording (Predicate.subject p) == Just (Text.pack "you")) && not (Predicate.implied p) && Foldable.null (Predicate.after p) && Maybe.isNothing (Predicate.mana p) && Maybe.isJust (Predicate.mana q) && Foldable.null (Predicate.after q)) *> [(Prose.sentence (clauseText p <> Text.pack " and " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)]
     in if not (Foldable.null (Predicate.after p)) || Maybe.isJust (Predicate.mana p) || Maybe.isJust (Predicate.mana q)
          then apart <> manaAfterYou
          -- Free for "you": repeated (Ancient Craving) or not (Ambition's Cost).
          -- Free: "and" (Ancient Craving) or ", then" (Owl Familiar).
          else
            if sameSubject p q
              then
                (Monad.guard (fmap Target.wording (Predicate.subject q) == Just (Text.pack "you")) *> [(Prose.sentence (clauseText p <> Text.pack " and " <> clauseText q) <> trailing q, allMentions p <> allMentions q)])
                  <> [(Prose.sentence (clauseText p <> Text.pack " and " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)]
                  <> [(Prose.sentence ((if Predicate.implied p then Predicate.verb p else clauseText p) <> Text.pack ", then " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)]
                  <> sharedAmount
                  -- Free: two imperatives joined by "and" (Make It So's "create a 1/1
                  -- red Officer creature token and draw two cards").
                  <> (Monad.guard (Predicate.implied p && Predicate.implied q) *> [(Prose.sentence (Predicate.verb p <> Text.pack " and " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)])
                  -- Free: two imperatives joined by ", then" (Krenko, Tin Street
                  -- Kingpin's "put a +1/+1 counter on ~, then create a number of ...").
                  <> (Monad.guard (Predicate.implied p && Predicate.implied q) *> [(Prose.sentence (Predicate.verb p <> Text.pack ", then " <> Predicate.verb q) <> trailing q, allMentions p <> Predicate.mentions q)])
                  -- Free: a verb both imperatives share, said once (Forbidden
                  -- Friendship's "Create a 1/1 ... token with haste and a 1/1 ...
                  -- token").
                  <> do
                    Monad.guard (Predicate.implied p)
                    Monad.guard (Predicate.implied q)
                    let word = fst (Text.Extra.breakOn (Text.pack " ") (Predicate.verb p)) <> Text.pack " "
                    Monad.guard (Text.isPrefixOf word (Predicate.verb q))
                    [(Prose.sentence (Predicate.verb p <> Text.pack " and " <> Text.drop (Text.length word) (Predicate.verb q)) <> trailing q, allMentions p <> Predicate.mentions q)]
                  -- Free: ", then you" (Wall Crawl).
                  <> (Monad.guard (fmap Target.wording (Predicate.subject q) == Just (Text.pack "you")) *> [(Prose.sentence ((if Predicate.implied p then Predicate.verb p else clauseText p) <> Text.pack ", then " <> clauseText q) <> trailing q, allMentions p <> allMentions q)])
                  -- Free for one count read twice: "equal to" each time, above, or one
                  -- X defined once (Graveborn Muse's "you draw X cards and lose X life,
                  -- where X is the number of Zombies you control").
                  <> do
                    (vp, vq, e) <- sharedX
                    pure (Prose.sentence (clauseText p {Predicate.verb = vp} <> Text.pack " and " <> vq <> Text.pack ", where X is " <> e) <> trailing q, allMentions p <> Predicate.mentions q)
                  -- Free: two sentences (Vraska's Final Mercy's "You lose 2 life.
                  -- Empower Jace 6.").
                  <> apart
                  -- Free: the same X with the second "you" restated (Champion of
                  -- Dusk's "you draw X cards and you lose X life, where X is").
                  <> togetherX
                  -- Free: an imperative joined to "you" restated (Shinra
                  -- Reinforcements's "mill three cards and you gain 3 life").
                  <> imperativeAnd
              -- Free: two sentences (Afterlife Insurance), "and" (Bad Deal) or, after
              -- an imperative, ", then" (Macabre Waltz) or "and" (Sorcerer's Strongbox).
              else
                if Predicate.implied p || Predicate.implied q
                  then apart <> apartRestated <> together <> togetherX <> thenImperative <> statedThenImperative <> statedAndImperative <> andImperative <> imperativeAnd <> imperativeThen
                  -- Free: "and" (Vampiric Feast), two sentences (Soul Shred) or, after an
                  -- instruction naming no subject, ", then" (Rust Harvester).
                  else together <> apart <> togetherX <> durationFirst <> durationLast <> durationFirstX <> subjectlessThen <> sourceAgain <> thosePlayers
  _ -> []

-- | A verb ending "NOUN equal to E" as "X NOUN" and E: "draw cards equal to
-- the number of ..." is "draw X cards" where X is that number (CR 107.3). A
-- verb "deals damage equal to E to R" is "deals X damage to R", for each way
-- of reading the words after "equal to" as E and R.
equalToX :: Text.Text -> [(Text.Text, Text.Text)]
equalToX v =
  let splits e = do
        let parts = Text.Extra.splitOn (' ' :| "to ") e
        n <- [1 .. Foldable.length parts - 1]
        let (a, b) = splitAt n parts
        pure (Text.intercalate (Text.pack " to ") a, Text.intercalate (Text.pack " to ") b)
   in let (before, rest) = Text.Extra.breakOn (Text.pack " equal to ") v
       in case (Text.stripPrefix (Text.pack " equal to ") rest, reverse (Text.words before)) of
            (Just e, noun : verbs@(_ : _))
              | not (Text.null e) ->
                  (Text.unwords (reverse verbs <> [Text.pack "X", noun]), e)
                    : fmap (\(amount, recipients) -> (Text.unwords (reverse verbs <> [Text.pack "X", noun]) <> Text.pack " to " <> recipients, amount)) (filter (\(amount, recipients) -> (noun == Text.pack "damage") && not (Text.null amount) && not (Text.null recipients)) (splits e))
            _ -> []

-- | Whether two predicates have one subject, so the second can drop it: the
-- same words, or a second naming the first's target again ("Target creature
-- gains vigilance until end of turn and can't be blocked this turn", Pym
-- Particles).
sameSubject :: Predicate.Predicate -> Predicate.Predicate -> Bool
sameSubject p q = case (Predicate.subject p, Predicate.subject q) of
  (Just a, Just b) -> a == b || (not (Foldable.null (Target.antecedents b)) && Target.antecedents b == Target.mentions a)
  _ -> False

-- | The sentences that must follow a predicate, each after a space.
trailing :: Predicate.Predicate -> Text.Text
trailing p = Text.concat (fmap (Text.pack " " <>) (Predicate.after p))

-- | The predicate as a sentence of its own, followed by the ones that must
-- follow it.
sentences :: Predicate.Predicate -> Text.Text
sentences p = Prose.sentence (if Predicate.implied p then Predicate.verb p else clauseText p) <> trailing p

-- | The predicate as an independent clause, without a full stop.
clauseText :: Predicate.Predicate -> Text.Text
clauseText p = case Predicate.subject p of
  Nothing -> Predicate.verb p
  Just s -> Target.wording s <> Text.pack " " <> Predicate.verb p

-- | Every slot the predicate names, its subject's included.
allMentions :: Predicate.Predicate -> [SlotName.SlotName]
allMentions p = foldMap Target.mentions (Predicate.subject p) <> Predicate.mentions p

-- | One instruction's predicate; none for an instruction not spelled out here
-- yet. The arms are grouped by the module wording them, which is the lane
-- of the renderer's totality work (#9868) that grows them.
effect :: Target.Context -> Effect.Effect Card.Card Continuous.Ability -> [Predicate.Predicate]
effect context e = case e of
  -- Objects, zones and libraries: Parun.Oracle.Effect.Object.
  Effect.ModifyTarget {} -> []
  Effect.ChangeText {} -> []
  Effect.Search s -> Object.searched context s
  Effect.ExileAllGraveyards {} -> []
  Effect.Destroy d -> Object.destroyed context d
  Effect.Sacrifice s -> Object.sacrificed context s
  Effect.Attach {} -> []
  Effect.AttachAsThoughCreature {} -> []
  Effect.AttachTarget {} -> []
  Effect.AttachTargetToEach {} -> []
  Effect.AttachBound {} -> []
  Effect.AttachAll {} -> []
  Effect.Unattach {} -> []
  Effect.Host {} -> []
  Effect.MoveToZone m -> Object.moved context m
  Effect.Mill m -> Object.milled context m
  Effect.Reveal r -> Object.revealedTop r
  Effect.FromOutsideTheGame {} -> []
  Effect.ExileThisSpell {} -> []
  Effect.LookAt {} -> []
  Effect.Arrange {} -> []
  Effect.Scry s -> Object.scried context s
  Effect.Surveil {} -> []
  Effect.Fateseal {} -> []
  Effect.Clash {} -> []
  Effect.AsYouCascade {} -> []
  Effect.Explore {} -> []
  Effect.Connive {} -> []
  Effect.ExchangeZones {} -> []
  Effect.ExchangeCardZones {} -> []
  Effect.SetOwner {} -> []
  Effect.ExchangeOwnership {} -> []
  Effect.Create c -> Object.created context c
  Effect.Conjure {} -> []
  Effect.CreateCopy {} -> []
  Effect.BecomeCopy {} -> []
  Effect.CopyStackObject c -> Object.copied context c
  Effect.SetX {} -> []
  Effect.Replace r -> Object.regenerated context r
  Effect.Counter c -> Object.countered context c
  Effect.PutCounters p -> Object.placed context p
  Effect.Divide {} -> []
  Effect.RemoveCounters {} -> []
  Effect.RemoveCountersAmong r -> Object.removedCountersAmong context r
  Effect.MoveCounters m -> Object.movedCounters context m
  Effect.PutCountersFrom {} -> []
  Effect.PutCounterOfEachKind {} -> []
  Effect.Tap t -> Object.tapped context t
  Effect.Untap t -> Monad.guard (Maybe.isNothing (Untap.untapper t)) *> Object.untapped context (Untap.ref t)
  Effect.Detain {} -> []
  Effect.Goad {} -> []
  Effect.TriggerAbilityOf {} -> []
  Effect.ChooseSides {} -> []
  Effect.Pair {} -> []
  Effect.DoesNotUntapNext {} -> []
  Effect.ReturnDuringNextUntap {} -> []
  Effect.Transform {} -> []
  Effect.Convert {} -> []
  Effect.Flip {} -> []
  Effect.Meld {} -> []
  Effect.PhaseOut p -> Object.phasedOut context p
  Effect.TurnFaceDown {} -> []
  Effect.TurnFaceUp {} -> []
  Effect.RemoveFromCombat {} -> []
  Effect.BecomesBlocked {} -> []
  Effect.BlockAttacker {} -> []
  Effect.JoinAttack {} -> []
  Effect.ReselectAttack {} -> []
  Effect.SwitchBlockers {} -> []
  Effect.ExchangeBlocks {} -> []
  Effect.GainControl g -> Object.controlled context g
  Effect.ExchangeControl {} -> []
  Effect.RequireBlock r -> Object.requiredBlock context r
  Effect.RequireAttack {} -> []
  Effect.Prohibit p -> Object.prohibited context p
  Effect.ForbidAttack {} -> []
  Effect.ForbidBeingBlocked f -> Object.unblockable context f
  Effect.WaiveRule {} -> []
  Effect.BecomeProtector {} -> []
  Effect.Designate {} -> []
  Effect.SetClassLevel {} -> []
  Effect.Undesignate {} -> []
  Effect.LoseEmblem {} -> []
  Effect.SetHalfLocked {} -> []
  Effect.CounterAndMark {} -> []
  Effect.Specialize _ -> []
  Effect.Combine _ -> []
  Effect.Mentor {} -> []
  Effect.Exploit {} -> []
  Effect.ExileHaunting {} -> []
  Effect.ChoosePermanents {} -> []
  Effect.ExileHandThenDraw {} -> []
  Effect.Proliferate {} -> []
  Effect.Bolster {} -> []
  Effect.Adapt {} -> []
  Effect.Amass a -> Object.amassed context a
  Effect.Blight {} -> []
  Effect.Earthbend {} -> []
  Effect.Airbend {} -> []
  Effect.Assimilate {} -> []
  Effect.ResolveSpell {} -> []
  Effect.Forage {} -> []
  Effect.Populate {} -> []
  Effect.Learn {} -> []
  Effect.TimeTravel {} -> []
  Effect.HoldTurnEffect {} -> []
  Effect.Recruit {} -> []
  Effect.Discover d -> Object.discovered context d
  Effect.Cloak {} -> []
  Effect.ManifestDread {} -> []
  Effect.ShuffleIntoLibrary {} -> []
  Effect.Ante {} -> []
  Effect.PutSticker {} -> []
  Effect.Shuffle {} -> []
  Effect.OfferCast o -> Object.offeredCopy o
  Effect.OfferNamedCopy {} -> []
  Effect.OfferNotedCopy {} -> []
  Effect.GrantPlayFromExile {} -> []
  Effect.GrantCopyCast {} -> []
  Effect.GrantLookAtExiled {} -> []
  Effect.MakePlotted {} -> []
  Effect.ChangeCommander {} -> []
  Effect.MakeForetold {} -> []
  Effect.MakeWarped {} -> []
  Effect.ForEach f -> Object.regeneratedEach context f
  Effect.Heal {} -> []
  Effect.ChooseNewTargets {} -> []
  Effect.ChangeTargets {} -> []
  -- Players, damage and life: Parun.Oracle.Effect.Player.
  Effect.DealDamage d -> Player.dealDamage context d
  Effect.Fight {} -> []
  Effect.AddMana a -> Player.addedMana context a
  Effect.ActivateManaAbilities {} -> []
  Effect.ActivateWithoutPaying {} -> []
  Effect.MoveMana {} -> []
  Effect.RestartGame {} -> []
  Effect.ControlPlayerNext {} -> []
  Effect.ControlPlayerThisResolution {} -> []
  Effect.Draw d -> Player.drew context d
  Effect.Discard d -> Player.discarded context d
  Effect.LoseLife l -> Player.lost context l
  Effect.GainLife g -> Player.gained context g
  Effect.ExchangeLifeTotals {} -> []
  Effect.ExchangeValues {} -> []
  Effect.SetLifeTotal {} -> []
  Effect.LoseGame who -> Player.lostGame context who
  Effect.WinGame {} -> []
  Effect.ResetCommanderTax {} -> []
  Effect.AddCompanions {} -> []
  Effect.GiveFromOutsideTheGame {} -> []
  Effect.BecomeStartingPlayer {} -> []
  Effect.RemoveCommanderDamage {} -> []
  Effect.RemoveFromGame {} -> []
  Effect.DrawGame {} -> []
  Effect.WinnerWinsMatch {} -> []
  Effect.RedistributeLifeTotals {} -> []
  Effect.IncreaseSpeed {} -> []
  Effect.SetCoolness {} -> []
  Effect.DecreaseSpeed {} -> []
  Effect.SkipPhase k -> Player.skipped context k
  Effect.PreventNextDamage p -> Player.prevented context p
  Effect.LaterPayment {} -> []
  Effect.PreventAllDamage {} -> []
  Effect.NextDamageInstance {} -> []
  Effect.RedirectDamage {} -> []
  Effect.GainPlayerCounters {} -> []
  Effect.RemovePlayerCounters {} -> []
  Effect.PayAny {} -> []
  Effect.ChooseNumber {} -> []
  Effect.ChooseCounterKind {} -> []
  Effect.BindAmount {} -> []
  Effect.BindPlayers {} -> []
  Effect.BindObjects {} -> []
  Effect.BindLeaders {} -> []
  Effect.AddPhases {} -> []
  Effect.AddStep {} -> []
  Effect.EndTurn {} -> []
  Effect.EndCombatPhase {} -> []
  Effect.AffectPlayers {} -> []
  Effect.CreateEmblem {} -> []
  Effect.BecomeMonarch {} -> []
  Effect.TakeTheInitiative {} -> []
  Effect.Firebend {} -> []
  Effect.GiveGift {} -> []
  Effect.ItBecomes {} -> []
  Effect.PlaySubgame {} -> []
  Effect.ChoosePlayer {} -> []
  Effect.ChoosePlayerAtRandom {} -> []
  Effect.ChooseDamageSource {} -> []
  Effect.ChooseCastSpell {} -> []
  Effect.ChooseGroup {} -> []
  Effect.RollDie {} -> []
  Effect.Rethrow {} -> []
  Effect.RerollStoredResults {} -> []
  Effect.FlipCoin f -> Player.flipped context f
  Effect.Guess {} -> []
  Effect.Note {} -> []
  Effect.MarkTracker {} -> []
  Effect.ChooseCardName {} -> []
  Effect.ChooseQuality {} -> []
  Effect.TemptWithTheRing {} -> []
  Effect.OpenAttraction {} -> []
  Effect.RollToVisit {} -> []
  Effect.Assemble {} -> []
  Effect.Reassemble {} -> []
  Effect.Crank {} -> []
  Effect.Planeswalk {} -> []
  Effect.ChaosEnsues {} -> []
  Effect.RollPlanarDie -> Player.rolledPlanarDie context
  Effect.Abandon -> Player.abandoned context
  Effect.ResetModes -> []
  Effect.SetInMotion {} -> []
  Effect.ClaimPrize {} -> []
  Effect.Venture {} -> []
  Effect.PlayerSacrifices s -> Player.sacrificedBy context s
  Effect.Vote {} -> []
  Effect.Bid {} -> []
  Effect.TakeExtraTurn {} -> []
  Effect.ReverseTurnOrder {} -> []
  -- Instructions that run others, which an arm module cannot word without
  -- this function.
  Effect.ArmDelayedTrigger {} -> []
  Effect.ForEachNumber {} -> []
  Effect.Repeat {} -> []
  Effect.RepeatIf {} -> []
