{-# LANGUAGE Safe #-}

-- Changes an instruction makes to what objects are, for a time or for good (CR
-- 611.2, CR 613.1).
module Parun.Oracle.Syntax.Changing where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Control as Control
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Forbidding as Forbidding
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | Whether an effect is a change to what an object is.
modifying :: Effect -> Bool
modifying e = case e of
  Effect.ModifyTarget _ -> True
  _ -> False

-- | A change to what permanents are for a time (CR 611.2): power and toughness
-- first, then keywords and quoted abilities.
change :: Grammar [Modification.Modification Ability] -> Mood.Mood -> Grammar [Effect]
change quotation mood =
  let make (r, ms) = fmap (\m -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = m, ModifyTarget.ref = r, ModifyTarget.each = Nothing}) ms
      modified e = case e of
        Effect.ModifyTarget m -> Just (ModifyTarget.ref m, ModifyTarget.modification m)
        _ -> Nothing
      match es = do
        ms <- traverse modified es
        case ms of
          (r, _) : _ -> Just (r, fmap snd ms)
          [] -> Nothing
      -- "Gets +1/+1 for each creature you control", which the words put after a
      -- duration following it.
      increased = Grammar.partial multiplied divided (Grammar.both resizing each)
      each = Grammar.before " for each " (Count.counting Oracle.Filter.Singular)
      multiplied (m, q) = case m of
        Modification.ModifyPowerToughness c -> fmap (Modification.ModifyPowerToughness . uncurry ModifyPowerToughness.MkModifyPowerToughness) (Count.resized Count.floored ((ModifyPowerToughness.power c, ModifyPowerToughness.toughness c), q))
        _ -> Nothing
      divided m = case m of
        Modification.ModifyPowerToughness c -> do
          ((p, t), q) <- Count.unresized (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c)
          Just (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t), Count.unfloored q)
        _ -> Nothing
      verbs number =
        let (gets, gains) = case number of
              -- "The Neutrinos get": a name may be plural.
              Oracle.Filter.Singular | mood /= Mood.Had -> ((" gets ", [" gets an additional ", " also gets ", " get "]), (" gains ", [" also gains "]))
              _ -> ((" get ", [" get an additional ", " also get "]), (" gain ", [" also gain "]))
            opened (literal, others) g = Grammar.choice (Grammar.before literal g : fmap (\other -> Scope.rarely (Grammar.before other g)) others)
            grown = opened gets (Grammar.choice [resizing, increased, booked])
            keywords = opened gains (Becoming.granted quotation)
         in Grammar.choice
              [ -- What one thing alone is for each of, the words put last.
                Grammar.only (opened gets (Grammar.choice [resizing, Scope.rarely increased, booked])),
                -- "Gains trample and gets +2/+2".
                Grammar.partial (\(ks, p) -> Just (ks <> [p])) (\as -> case List.unsnoc as of Just (ks@(_ : _), p) -> Just (ks, p); _ -> Nothing) (Grammar.both keywords (Grammar.before " and" grown)),
                Grammar.embed (uncurry (:)) List.uncons (Grammar.both grown (Grammar.before " and" keywords)),
                keywords
              ]
      said number =
        Grammar.embed make match $
          Grammar.choice
            [ Grammar.both (Reference.subject number) (verbs number),
              Grammar.expecting (Grammar.verbatim "assign") (Grammar.both (Reference.subject number) (Grammar.only (Grammar.before " " (Static.sturdy (if mood == Mood.Had then Oracle.Filter.Plural else number)))))
            ]
      -- "Target Elf creature gets +2/+2 and has trample for as long as ~ remains
      -- tapped", which no other duration words so.
      having number =
        let (gets, has) = case number of
              Oracle.Filter.Singular -> (" gets ", "has ")
              Oracle.Filter.Plural -> (" get ", "have ")
            keywords = Grammar.before has (Becoming.granted quotation)
            worded = Grammar.choice [Grammar.before " " keywords, Grammar.embed (uncurry (:)) List.uncons (Grammar.both (Grammar.before gets resizing) (Grammar.before " and " keywords))]
         in Grammar.embed make match (Grammar.both (Reference.subject number) worded)
      lingering :: Grammar ([Effect], Duration.Duration)
      lingering =
        let g :: Grammar ([Effect], Duration.Duration)
            g = Grammar.both (Grammar.choice [having Oracle.Filter.Singular, having Oracle.Filter.Plural]) Time.lingering
         in g {Grammar.parse = \s t -> Monad.guard (Text.isInfixOf (Text.pack "for as long as ") t) *> Grammar.parse g s t}
      together :: Grammar [Effect]
      -- Several subjects share one duration, or each has its own.
      together = Grammar.distinct (Grammar.chunked (Grammar.word " and ") one)
      one :: Grammar [Effect]
      one = Reference.wanting . Grammar.admitting (const (not . Foldable.any (maybe False severally_ . modified))) $ Grammar.choice [said Oracle.Filter.Plural, said Oracle.Filter.Singular]
      -- "Each attacking creature gets +1/+0 for each land defending player
      -- controls" is of each creature's own (CR 508.5a), which one number for all
      -- of them is not.
      severally_ (r, m) = case (r, m) of
        (ObjectRef.EachMatching _, Modification.ModifyPowerToughness c) -> Foldable.any defended (Foldable.concatMap SharedAmount.within [ModifyPowerToughness.power c, ModifyPowerToughness.toughness c])
        _ -> False
      defended q = case q of
        Quantity.Count c -> Foldable.elem (Filter.ControlledByRole PlayerRole.Defending) (Noun.conjuncts (Count.Type.filter c))
        _ -> False
      -- "Until end of turn, ~ gets +1/+0 and creatures you control gain trample",
      -- which 'together' reads.
      sharing :: Grammar [Effect]
      sharing =
        let sole es = Foldable.all (== fmap fst (Maybe.listToMaybe es >>= modified)) (fmap (fmap fst . modified) es)
            apart_ es = case List.span ((== fmap fst (Maybe.listToMaybe es >>= modified)) . fmap fst . modified) es of
              (a@(_ : _), b@(_ : _)) | sole b, not (Foldable.any quoting es) -> [(a, b)]
              _ -> []
         in (Grammar.before "until end of turn, " (Grammar.partial (Just . uncurry (<>)) (Maybe.listToMaybe . apart_) (Grammar.both one (Grammar.before " and " one)))) {Grammar.parse = \_ _ -> mempty}
      quoting e = case fmap snd (modified e) of
        Just (Modification.GainAbility _) -> True
        _ -> False
      saying wanted = Grammar.admitting (const ((== wanted) . Foldable.any quoting))
      -- One duration for all of it, which 'make' leaves at the end of the turn.
      dated es d = fmap (\e -> case e of Effect.ModifyTarget m -> Effect.ModifyTarget m {ModifyTarget.duration = d}; _ -> e) es
      undated es = do
        Effect.ModifyTarget m : _ <- Just es
        let d = ModifyTarget.duration m
            plain = dated es Duration.UntilEndOfTurn
        Monad.guard (dated plain d == es)
        Just (plain, d)
      lasting :: Grammar ([Effect], Duration.Duration) -> Grammar [Effect]
      lasting = Grammar.partial (Just . uncurry dated) undated
      leading = lasting (Grammar.partial (\(d, es) -> Just (es, d)) (\(es, d) -> Just (d, es)) (Grammar.both Time.leading together))
      -- "It gains haste": for good (CR 611.2a), said of what was named before.
      -- Of anything else a sentence with no duration may be missing one.
      settled s = Foldable.all (\e -> case fmap fst (modified e) of Just (ObjectRef.InSlot slot) -> Foldable.elem slot (Scope.antecedent s <> Scope.befallen s <> (Monad.guard (Scope.housed s) *> [Target.selfSlot])); _ -> False)
      whole = Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Attempt.at t (Monad.guard (Text.null t || Text.isPrefixOf (Text.pack ".") t) *> [(Duration.Indefinite, s, t)]), Grammar.render = \s d -> Monad.guard (d == Duration.Indefinite) *> [(Text.empty, s)]}
      following = Grammar.admitting (\s (es, d) -> d /= Duration.Indefinite || settled s es) (Grammar.both together (Grammar.choice [Time.trailing, whole]))
      -- "Gets +1/+1 until end of turn for each creature you control".
      each_ :: Grammar ([Effect], Duration.Duration)
      each_ =
        Grammar.mentioning " for each " $
          Grammar.partial
            (\((es, d), q) -> do [Effect.ModifyTarget m] <- Just es; n <- multiplied (ModifyTarget.modification m, q); Monad.guard (not (severally_ (ModifyTarget.ref m, n))); Just ([Effect.ModifyTarget m {ModifyTarget.modification = n}], d))
            (\(es, d) -> do [Effect.ModifyTarget m] <- Just es; (n, q) <- divided (ModifyTarget.modification m); Just (([Effect.ModifyTarget m {ModifyTarget.modification = n}], d), q))
            (Grammar.both (Grammar.both one Time.trailing) each)
   in -- A quoted ability comes last, so the duration is said before it.
      Grammar.choice
        ( (Monad.guard (mood == Mood.Stated) *> [saying True leading])
            <> [lasting each_, lasting following, lasting lingering]
            <> (Monad.guard (mood == Mood.Stated) *> [saying False leading, sharing])
        )

-- | "Creatures you control gain flying until end of turn if a creature you control
-- has flying. The same is true for first strike, ..." (CR 702.1c): each such
-- keyword any of the objects given have.
assembled :: Grammar [Effect]
assembled =
  let gained r (holders, among) k = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.GainKeywordsAmong k holders among, ModifyTarget.ref = r, ModifyTarget.each = Nothing}
      make ((r, k), ((held, l), ks)) = Monad.guard (k == l) *> Just (flip (gained r) <$> (k : ks) <*> held)
      match es = do
        ks <- traverse (\e -> case e of Effect.ModifyTarget m | Modification.GainKeywordsAmong k holders among <- ModifyTarget.modification m -> Just (ModifyTarget.ref m, (k, (holders, among))); _ -> Nothing) es
        (r, (k, _)) <- Maybe.listToMaybe ks
        let (first, rest) = List.span ((== k) . fst . snd) ks
        Just ((r, k), ((fmap (snd . snd) first, k), ListUtils.nubOrd (fmap (fst . snd) rest)))
      creature = Filter.HasCardType CardType.Creature
      owned holder = Filter.HeldBy holder (ControllerRelation.Related PlayerRelation.You)
      yours zone holder = (KeywordHolders.InZone zone, Filter.And [creature, owned holder])
      among_ held opening closing = Grammar.partial (Just . (,) held) (\(h, k) -> Monad.guard (h == held) *> Just k) (Grammar.before opening (Grammar.after Static.designated closing))
      holding :: Grammar ([(KeywordHolders.KeywordHolders, Filter.Filter Keyword.Keyword)], KeywordDesignator.KeywordDesignator Keyword.Keyword)
      holding =
        Grammar.choice
          [ among_ [yours Zone.Battlefield Holder.Controller] "a creature you control has " "",
            among_ [yours Zone.Battlefield Holder.Controller] "you control a creature with " "",
            among_ [yours Zone.Graveyard Holder.Owner] "a creature card in your graveyard has " "",
            among_ [yours Zone.Battlefield Holder.Controller, (KeywordHolders.InZone Zone.Hand, owned Holder.Owner)] "a creature you control or a card in your hand has " ""
          ]
      gaining number = Grammar.both (Reference.subject number) (Grammar.before (case number of Oracle.Filter.Singular -> " gains "; Oracle.Filter.Plural -> " gain ") Static.designated)
   in Grammar.mentioning ". the same is true for " . Reference.forgetting . Grammar.partial make (\es -> Monad.mfilter ((== Just es) . make) (match es)) $
        Grammar.both
          (Grammar.after (Grammar.choice (fmap gaining [Oracle.Filter.Plural, Oracle.Filter.Singular])) " until end of turn if ")
          (Grammar.both holding (Grammar.before ". The same is true for " (Grammar.listed "and" Static.designated)))

-- | What players gain for a time, the permanents beside them too: "you and
-- permanents you control gain hexproof until end of turn", "until your next turn,
-- your life total can't change and you gain protection from everything" (CR
-- 702.11c, CR 702.16b).
shielded :: Grammar [Modification.Modification Ability] -> Grammar [Effect]
shielded quotation =
  let affecting relation e = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilEndOfTurn, AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related relation), AffectPlayers.effect = e}
      modifying_ r m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = m, ModifyTarget.ref = r, ModifyTarget.each = Nothing}
      affected e = case e of
        Effect.AffectPlayers a | AffectedPlayers.Scoped (PlayerScope.Related relation) <- AffectPlayers.players a -> Just (relation, AffectPlayers.effect a)
        _ -> Nothing
      modified e = case e of
        Effect.ModifyTarget m -> Just (ModifyTarget.ref m, ModifyTarget.modification m)
        _ -> Nothing
      alike :: (Eq a) => [(a, b)] -> Maybe (a, [b])
      alike xs = case xs of
        (a, _) : _ | Foldable.all ((== a) . fst) xs -> Just (a, fmap snd xs)
        _ -> Nothing
      choosing = Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = Becoming.colorChosen, ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player Reference.you, ChooseQuality.among = Nothing}
      -- Whether a color is chosen for it first.
      gained :: Grammar (Bool, [PlayerEffect.PlayerEffect])
      gained =
        Grammar.choice
          [ Grammar.partial (Just . (,) False) (\(chosen, es) -> Monad.guard (not chosen) *> Just es) Syntax.Keyword.shielding,
            Grammar.exactly "protection from the color of your choice" (True, [PlayerEffect.HasProtectionFrom (Filter.HasChosenColor Nothing)])
          ]
      chosenFirst chosen es = (Monad.guard chosen *> [choosing]) <> es
      unchosen es = case es of
        e : rest | e == choosing -> (True, rest)
        _ -> (False, es)
      alone :: Grammar [Effect]
      alone =
        Grammar.embed
          (\(relation, (chosen, es)) -> chosenFirst chosen (fmap (affecting relation) es))
          (\es -> let (chosen, rest) = unchosen es in fmap (fmap ((,) chosen)) (traverse affected rest >>= alike))
          (Grammar.both (Grammar.after Forbidding.together " gain ") gained)
      shared :: Grammar [Effect]
      shared =
        Grammar.partial
          (\(r, (chosen, es)) -> fmap (\ks -> chosenFirst chosen (fmap (affecting PlayerRelation.You) es <> fmap (modifying_ r . Modification.GainKeyword) ks)) (Syntax.Keyword.borne es))
          ( \es -> do
              let (chosen, rest) = unchosen es
                  (players, permanents) = List.span (Maybe.isJust . affected) rest
              (PlayerRelation.You, effects) <- traverse affected players >>= alike
              (r, ms) <- traverse modified permanents >>= alike
              ks <- Syntax.Keyword.borne effects
              Monad.guard (ms == fmap Modification.GainKeyword ks)
              Just (r, (chosen, effects))
          )
          (Grammar.both (Grammar.before "you and " (Grammar.after (Grammar.choice [Reference.subject Oracle.Filter.Plural, Reference.subject Oracle.Filter.Singular]) " gain ")) gained)
      fixed :: Grammar [Effect]
      fixed = Grammar.embed (fmap (affecting PlayerRelation.You)) (fmap (fmap snd) . traverse affected) Forbidding.unchanging
      -- Beside one of those: "..., and permanents you control gain hexproof".
      others :: Grammar [Effect]
      others = Grammar.embed (\(r, ms) -> fmap (modifying_ r) ms) (traverse modified Monad.>=> alike) (Grammar.both (Reference.subject Oracle.Filter.Plural) (Grammar.before " gain " (Becoming.granted quotation)))
      together :: Grammar [Effect]
      together = Grammar.distinct (Grammar.admitting (const (Foldable.any (Maybe.isJust . affected))) (Grammar.chunked (Grammar.choice [Grammar.word " and ", Grammar.word ", and "]) (Grammar.choice [shared, alone, fixed, others])))
      lasts e = case e of
        Effect.AffectPlayers a -> Just (AffectPlayers.duration a)
        Effect.ModifyTarget m -> Just (ModifyTarget.duration m)
        _ -> Nothing
      dated d e = case e of
        Effect.AffectPlayers a -> Effect.AffectPlayers a {AffectPlayers.duration = d}
        Effect.ModifyTarget m -> Effect.ModifyTarget m {ModifyTarget.duration = d}
        _ -> e
      match es = do
        d <- Maybe.listToMaybe (Maybe.mapMaybe lasts es)
        Just (fmap (dated Duration.UntilEndOfTurn) es, d)
   in Grammar.whereSaid [" gain ", "life total can't change"] . Grammar.embed (\(es, d) -> fmap (dated d) es) match $
        Grammar.choice
          [ Grammar.both together Time.trailing,
            Grammar.partial (\(d, es) -> Just (es, d)) (\(es, d) -> Just (d, es)) (Grammar.both Time.leading together)
          ]

-- | "Enchanted creature and other creatures that share a creature type with it get
-- +1/+1 until end of turn", said by an Aura that is sacrificed for it.
crowned :: Grammar [Modification.Modification Ability] -> Mood.Mood -> Grammar [Effect]
crowned quotation mood =
  let slot = SlotName.MkSlotName (Text.pack "host")
      make es =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ObjectRef.HostOfBound (HostOfBound.MkHostOfBound Target.selfSlot Nothing False),
              ForEach.members = LoopMembers.Every,
              ForEach.slot = slot,
              ForEach.body = Seq.fromList es,
              ForEach.individually = False,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      inner = change quotation mood
      -- What is said of it as of any creature named before.
      (host, named) = (Text.pack "enchanted creature", Text.pack "that creature")
      others = Text.pack " and other "
      renamed = Text.replace (host <> others) (named <> others) . Text.toLower
      hosted s = s {Scope.antecedent = [slot], Scope.called = [Text.pack "creature"], Scope.gathered = Nothing, Scope.plural = False}
   in Reference.forgetting
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["enchanted creature and "],
            Grammar.parse = \s t -> do
              rest <- foldMap pure (Text.stripPrefix host t)
              Monad.guard (Text.isPrefixOf (Text.pack " and ") rest)
              (es, after, end) <- Grammar.parse inner (hosted s) (named <> rest)
              pure ([make es], after, end),
            Grammar.render = \s es -> do
              body <- case es of
                [Effect.ForEach f] | make (Foldable.toList (ForEach.body f)) == Effect.ForEach f -> [Foldable.toList (ForEach.body f)]
                _ -> []
              (t, after) <- Grammar.render inner (hosted s) {Scope.wanted = fmap renamed (Scope.wanted s), Scope.aimed = fmap renamed (Scope.aimed s)} body
              rest <- foldMap pure (Text.stripPrefix named t)
              pure (host <> rest, after {Scope.wanted = Scope.wanted s, Scope.aimed = Scope.aimed s})
          }

-- | A change to what objects are, until end of turn or for good: "~ becomes a
-- 3/3 Elemental creature until end of turn. It's still a land.", "target creature
-- loses all abilities and becomes a blue Frog with base power and toughness
-- 1/1", "target creature becomes the color of your choice" (CR 611.2, CR 613.1).
altered :: Grammar [Modification.Modification Ability] -> Mood.Mood -> Grammar [Effect]
altered quotation mood =
  let quality q = Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = q, ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player Reference.you, ChooseQuality.among = Nothing}
      modify duration r m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = duration, ModifyTarget.modification = m, ModifyTarget.ref = r, ModifyTarget.each = Nothing}
      make ((duration, (r, ss)), final) = do
        (q, ms) <- Becoming.taken ss
        Monad.guard (Foldable.any Becoming.isMaking ms && (duration /= Duration.Indefinite || lasting r ms))
        Monad.guard (duration /= Duration.Indefinite || not (stated r ms))
        kept <- maybe (Just ms) (const (Becoming.retained ms)) final
        let (bound, whom) = case r of
              ObjectRef.EachMatching f | Becoming.disturbed f kept -> ([Control.binding r], ObjectRef.InSlot Control.boundSlot)
              _ -> ([], r)
            -- A choice is made when the change that reads it is reached (CR 608.2c).
            (before, after) = List.break Becoming.reads_ kept
        Just (bound <> fmap (modify duration whom) before <> foldMap (pure . quality) q <> fmap (modify duration whom) after)
      -- "Enchanted creature loses all abilities" is a static ability, and "target
      -- creature loses all abilities" an instruction.
      lasting r ms =
        Foldable.any (\m -> case m of Modification.CardType {} -> True; Modification.CreatureSubtype {} -> True; Modification.LandSubtype {} -> True; Modification.Subtype {} -> True; Modification.Colors {} -> True; Modification.ChosenColor _ -> True; Modification.ChosenSubtype {} -> True; _ -> False) ms || case r of
          ObjectRef.InSlot slot -> slot /= Target.selfSlot
          _ -> False
      -- What a permanent just returned "has" it enters with (CR 611.2e), which
      -- this would give it only afterward.
      stated r ms = case r of
        ObjectRef.InSlot slot -> not (Text.isPrefixOf (Text.pack "target") (SlotName.unwrap slot)) && Foldable.all (\m -> case m of Modification.SetBasePowerToughness _ -> True; _ -> False) ms
        _ -> False
      matches es_ = do
        let (group, es) = case es_ of
              Effect.BindObjects b : rest -> (Just (BindObjects.objects b), rest)
              _ -> (Nothing, es_)
        (q, changes) <- case List.partition (\e -> case e of Effect.ChooseQuality _ -> True; _ -> False) es of
          ([], _) -> [(Nothing, es)]
          ([Effect.ChooseQuality c], rest) -> [(Just (ChooseQuality.quality c), rest)]
          _ -> []
        (ref, duration, ms) <- foldMap pure (changedAlike changes)
        let r = Maybe.fromMaybe ref group
        Monad.guard (Foldable.any Becoming.isMaking ms && Foldable.all Becoming.isSayable ms)
        let said final ms' = ((duration, (r, Becoming.steps q ms')), final)
        -- "In addition to its other types" is said sooner than "it's still a land".
        said Nothing ms : (flip (said . Just . Becoming.Still) <$> Becoming.unretained ms <*> Becoming.stillTypes ms)
      resized = Grammar.embed Becoming.Change (\s -> case s of Becoming.Change m -> Just m; _ -> Nothing) resizing
      several_ :: Grammar [Modification.Modification Ability] -> Grammar [Becoming.Step]
      several_ = Grammar.partial (Just . fmap Becoming.Change) (Monad.mfilter (not . Foldable.null) . traverse (\s -> case s of Becoming.Change m -> Just m; _ -> Nothing))
      verb number =
        let plural = mood == Mood.Had || number == Oracle.Filter.Plural
            says one many = if plural then many else one
         in Grammar.choice
              [ Grammar.before (says "becomes " "become ") (Grammar.choice [several_ (Becoming.described quotation Count.amount number), several_ (Grammar.only (Becoming.coloring number)), Becoming.electing number]),
                Grammar.before (says "has " "have ") (several_ (Grammar.only (Becoming.based Count.amount))),
                Grammar.before (says "loses " "lose ") (several_ Becoming.losing),
                Grammar.before (says "gets " "get ") (Grammar.only resized),
                Grammar.before (says "gains " "gain ") (Grammar.choice [Becoming.shielding, several_ (Grammar.exactly "all creature types" [Modification.AddEverySubtype SubtypeFamily.CreatureType]), several_ (Becoming.granted quotation)])
              ]
      -- Only a spell's colors are changed as it is one.
      spelt = Reference.inSlot (Grammar.choice [Reference.targetSpell, Reference.targetSpellOrPermanent])
      verbs = Becoming.joined between . verb
      between a b = case (a, b) of
        (Becoming.Change x, Becoming.Change y) -> Becoming.separate x y
        (Becoming.Choose _, _) -> False
        _ -> True
      forGood = Grammar.exactly "" Duration.Indefinite
      -- "All creatures become black and all lands become Swamps until end of turn"
      -- says how long of both.
      ending g = g {Grammar.parse = \s t -> Monad.mfilter (\(_, _, rest) -> not (Foldable.any (\w -> Text.isPrefixOf (Text.pack w) rest) [" and ", ", and "])) (Grammar.parse g s t)}
      timed :: Oracle.Filter.Number -> Grammar (Duration.Duration, (ObjectRef.ObjectRef, [Becoming.Step]))
      timed number =
        let told = Grammar.both (Grammar.after (Grammar.choice (Reference.subject number : (Monad.guard (number == Oracle.Filter.Singular) *> [spelt]))) " ")
            -- "Has base power and toughness 4/4 until end of turn and gains trample
            -- until end of turn".
            twiceTimed = Grammar.whereSaid [" until end of turn and "] (Scope.rarely (Grammar.both (Grammar.exactly "" Duration.UntilEndOfTurn) (Grammar.admitting (const ((> 1) . Foldable.length . snd)) (told (Grammar.chunked (Grammar.word " and ") (Grammar.after (verbs number) " until end of turn"))))))
            -- "That land is an Island in addition to its other types for as long as it
            -- has a flood counter on it".
            being = several_ (Becoming.described quotation Count.amount number)
            told_ = Grammar.choice [told (Grammar.before "is " being), Grammar.both (Reference.inSlot (Reference.pronoun "it's ")) being]
            standing = Grammar.partial (\(x, d) -> Just (d, x)) (\(d, x) -> Just (x, d)) (Grammar.both told_ Time.burdened)
         in Grammar.choice
              ( [Grammar.partial (\(x, d) -> Just (d, x)) (\(d, x) -> Just (x, d)) (Grammar.both (told (verbs number)) (Grammar.choice [Time.trailing, ending forGood])), twiceTimed]
                  <> (Monad.guard (mood == Mood.Stated) *> [Grammar.both Time.leading (ending (told (verbs number)))])
                  <> (Monad.guard (mood == Mood.Stated && number == Oracle.Filter.Singular) *> [standing])
              )
      whole = Grammar.choice (fmap (\number -> Grammar.both (timed number) (Becoming.stillAfter number)) [Oracle.Filter.Singular, Oracle.Filter.Plural])
      -- "They" after a group asked once are those it was.
      naming es s = case es of
        Effect.BindObjects _ : _ -> Control.boundTogether s
        _ -> s
   in Reference.noting
        naming
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens whole,
            -- One of these is in all such words, and to look is cheaper than to read.
            Grammar.parse = Grammar.parse (Grammar.whereSaid ["become", " base ", "lose", "protection from the color of your choice", "all creature types", "for as long as it has "] (Grammar.partial make (const Nothing) whole)),
            Grammar.render = \s es -> take 24 $ do
              said@(_, final) <- filter ((== Just es) . make) (matches es)
              (t, after) <- Grammar.render whole s said
              -- What X is ends its own sentence, after which 'retaining' says this.
              Monad.guard (Maybe.isNothing final || Scope.defined after == Scope.defined s)
              pure (t, after)
          }

-- | Whether two instructions in a row may be written apart. What an object is made
-- in one breath is not, which would be to word it in every way there is.
separable :: Effect -> Effect -> Bool
separable a b =
  let making e = case e of
        Effect.ModifyTarget m -> Becoming.isMaking (ModifyTarget.modification m)
        _ -> False
   in case (a, b) of
        (Effect.ChooseQuality _, Effect.ModifyTarget _) -> False
        (Effect.BindObjects _, _) -> False
        _ -> not (Maybe.isJust (changedAlike [a, b]) && (making a || making b))

-- | What some changes to the same objects for as long change, how long, and how.
changedAlike :: [Effect] -> Maybe (ObjectRef.ObjectRef, Duration.Duration, [Modification.Modification Ability])
changedAlike es = do
  ts <- traverse (\e -> case e of Effect.ModifyTarget m -> Just m; _ -> Nothing) es
  t <- Maybe.listToMaybe ts
  Monad.guard (Foldable.all (\x -> ModifyTarget.ref x == ModifyTarget.ref t && ModifyTarget.duration x == ModifyTarget.duration t) ts)
  Just (ModifyTarget.ref t, ModifyTarget.duration t, fmap ModifyTarget.modification ts)

-- | "~ becomes an X/X Elemental creature, where X is ... . It's still a land.":
-- the last sentence is of the first, whatever that ends with (CR 205.1b).
retaining :: Grammar [Effect] -> Grammar [Effect]
retaining g =
  let again es ms = fmap (\(e, m) -> case e of Effect.ModifyTarget x -> Effect.ModifyTarget x {ModifyTarget.modification = m}; _ -> e) (zip es ms)
      whole = Grammar.choice (fmap (Grammar.both g . Becoming.stillAfter) [Oracle.Filter.Singular, Oracle.Filter.Plural])
      make (es, final) = do
        _ <- final
        (_, _, ms) <- changedAlike es
        fmap (again es) (Becoming.retained ms)
      read_ = Grammar.partial make (const Nothing) whole
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = Grammar.parse (Grammar.whereSaid [", where x is "] (Grammar.whereSaid [". it's still ", ". they're still "] read_)),
          Grammar.render = \s es -> do
            (_, _, ms) <- foldMap pure (changedAlike es)
            before <- Becoming.unretained ms
            (t, after) <- Grammar.render g s (again es before)
            let number = if Text.isInfixOf (Text.pack " becomes ") t then Oracle.Filter.Singular else Oracle.Filter.Plural
            still <- Becoming.stillTypes ms
            (final, end) <- Grammar.render (Becoming.stillAfter number) after (Just (Becoming.Still still))
            pure (t <> final, end)
        }

-- | "~ loses this ability and becomes an Aura enchantment with enchant creature.
-- Attach it to target creature. You may pay {W} to end this effect" (CR 116.2c),
-- the ability losing itself by the name 'Quotation.activated' gives it.
licid :: Grammar [Effect]
licid =
  let becoming = [Modification.LoseNamedAbility Becoming.losingItself, Modification.CardType ChangeMode.Replace CardType.Enchantment, Modification.Subtype ChangeMode.Replace (Subtype.Listed ListedSubtype.Aura), Modification.GainEnchant (TargetSlot.required Pool.Creatures Nothing)]
      make (slot, price) = fmap (\m -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilPaid (UntilPaid.MkUntilPaid Reference.you (Just price) Nothing), ModifyTarget.modification = m, ModifyTarget.ref = ObjectRef.InSlot Target.selfSlot, ModifyTarget.each = Nothing}) becoming <> [Effect.Attach slot]
      match es = case es of
        Effect.ModifyTarget m : rest
          | Duration.UntilPaid (UntilPaid.MkUntilPaid _ (Just price) Nothing) <- ModifyTarget.duration m,
            Just (_, Effect.Attach slot) <- List.unsnoc rest ->
              Just (slot, price)
        _ -> Nothing
   in Grammar.embed make match $
        Grammar.both
          (Grammar.before (Reference.self <> " loses this ability and becomes an Aura enchantment with enchant creature. Attach it to ") (Reference.targetPermanent Oracle.Filter.Singular))
          (Grammar.before ". You may pay " (Grammar.after Syntax.Cost.cost " to end this effect"))

-- | A change to power and toughness only one card says.
booked :: Grammar (Modification.Modification Ability)
booked = Grammar.embed Modification.ModifyPowerToughness (\m -> case m of Modification.ModifyPowerToughness c -> Just c; _ -> Nothing) PhraseBook.changes

-- | "+2/+2", as an instruction gives it.
resizing :: Grammar (Modification.Modification Ability)
resizing =
  Grammar.embed
    (\(p, t) -> Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Count.floored p) (Count.floored t)))
    (\m -> case m of Modification.ModifyPowerToughness c -> Just (Count.unfloored (ModifyPowerToughness.power c), Count.unfloored (ModifyPowerToughness.toughness c)); _ -> Nothing)
    Number.change

-- | "Switch target creature's power and toughness until end of turn", or for good
-- (CR 613.4d, CR 611.2a).
switched :: Grammar Effect
switched =
  Grammar.embed
    (\(slot, duration) -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = duration, ModifyTarget.modification = Modification.SwitchPowerToughness, ModifyTarget.ref = ObjectRef.InSlot slot, ModifyTarget.each = Nothing})
    (\e -> case e of Effect.ModifyTarget m | ObjectRef.InSlot slot <- ModifyTarget.ref m -> Just (slot, ModifyTarget.duration m); _ -> Nothing)
    (Grammar.before "switch " (Grammar.both (Grammar.choice [Reference.pronoun "its", Grammar.after (Grammar.choice [Reference.source, Reference.that, Reference.targetPermanent Oracle.Filter.Singular]) "'s"]) (Grammar.choice [Grammar.exactly " power and toughness until end of turn" Duration.UntilEndOfTurn, Grammar.exactly " power and toughness" Duration.Indefinite])))
