{-# LANGUAGE Safe #-}

-- What spells and cards outside the battlefield are given (CR 109.2a, CR
-- 109.2b): "creature spells you cast have convoke", "each creature card in your
-- graveyard has scavenge. The scavenge cost is equal to its mana cost", "the
-- next spell you cast this turn has cascade". And what else an instruction makes
-- so of the spells cast this turn: "creature spells you cast this turn can't be
-- countered".
module Parun.Oracle.Syntax.Lending where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OwnPrice as OwnPrice
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

type Modification = Modification.Modification Ability

-- | "During your turn, each instant and sorcery card in your graveyard has
-- flashback. Its flashback cost is equal to its mana cost."
statics :: Grammar [Modification] -> Grammar Static.Statics
statics quotation =
  let make ((gate, (f, nth)), ms) = fmap (\some -> mempty {Static.changes = [Static.while (Affected.MatchingOffBattlefield f nth Nothing) gate some]}) (NonEmpty.nonEmpty ms)
      match s = case Static.changes s of
        [a] | Affected.MatchingOffBattlefield f nth Nothing <- StaticAbility.affected a -> Just ((StaticAbility.condition a, (f, nth)), Foldable.toList (StaticAbility.modifications a))
        _ -> Nothing
      while = Grammar.partial (\g -> case g of Static.While c -> Just (Just c); _ -> Nothing) (fmap Static.While) Static.opening
      body number verb = Grammar.both (subject number) (Grammar.before verb (Grammar.choice [Becoming.granted quotation, Grammar.only (priced "")]))
      plain =
        Grammar.choice
          [ body Oracle.Filter.Plural " have ",
            body Oracle.Filter.Singular " has ",
            -- They have it from CR 601.2a on either way.
            Scope.rarely (Grammar.closed (body Oracle.Filter.Plural " gain ") " as you cast them")
          ]
      nest = Grammar.partial (\(g, (who, ms)) -> Just ((g, who), ms)) (\((g, who), ms) -> Just (g, (who, ms)))
   in Grammar.partial
        make
        (\s -> Monad.mfilter ((== Just s) . make) (match s))
        (nest (Grammar.both (Grammar.choice [Grammar.exactly "" Nothing, while]) plain))

-- | Spells you cast, or cards in a zone.
subject :: Oracle.Filter.Number -> Grammar (Noun.Conjunct, Maybe TurnOrdinal.TurnOrdinal)
subject number =
  let always = Grammar.partial (\f -> Just (f, Nothing)) (\(f, nth) -> Monad.guard (Maybe.isNothing nth) *> Just f)
      yours p = Pricing.payer p == PlayerRelation.You && Maybe.isNothing (Pricing.targets p)
      priced_ = Grammar.partial (\p -> Monad.guard (yours p) *> Just (cast (Pricing.matching p), Pricing.nth p)) (\(f, nth) -> fmap (\g -> (Pricing.plainly CostSubject.Spells) {Pricing.matching = g, Pricing.payer = PlayerRelation.You, Pricing.nth = nth}) (uncast f))
      -- "Instant and sorcery spells players cast".
      anyones =
        Grammar.partial
          (Just . Noun.conjunction . (Filter.WasCastFrom Nothing :))
          (\f -> case Noun.conjuncts f of Filter.WasCastFrom Nothing : fs | Foldable.notElem controlled fs -> Just fs; _ -> Nothing)
          (Grammar.after (Noun.phrase Noun.Spell number) " players cast")
   in case number of
        Oracle.Filter.Plural -> Grammar.choice [priced_ Pricing.spells, always anyones, always (cards number)]
        Oracle.Filter.Singular ->
          Grammar.choice
            [ Grammar.before "each " (always (Grammar.partial (Just . cast) uncast (Grammar.choice [Grammar.partial (Just . fst) (\f -> Just (f, ())) (Pricing.casting number (Grammar.exactly " you cast" ())), Grammar.after (Noun.filtered (Noun.together Noun.Spell)) " you cast"]))),
              priced_ Pricing.ordinalSpell,
              Grammar.before "each " (always (cards number))
            ]

-- | A spell you cast, which a copy put on the stack isn't (CR 707.10).
cast :: Noun.Conjunct -> Noun.Conjunct
cast f =
  let fs = Noun.conjuncts f
   in Noun.conjunction ((Monad.guard (not (Foldable.any whence fs)) *> [Filter.WasCastFrom Nothing]) <> [controlled] <> fs)

uncast :: Noun.Conjunct -> Maybe Noun.Conjunct
uncast f = do
  let fs = Noun.conjuncts f
  Monad.guard (Foldable.elem controlled fs)
  Monad.guard (Foldable.elem (Filter.WasCastFrom Nothing) fs /= Foldable.any whence fs)
  Just (Noun.conjunction (filter (\g -> g /= controlled && g /= Filter.WasCastFrom Nothing) fs))

whence :: Noun.Conjunct -> Bool
whence f = case f of
  Filter.WasCastFrom (Just _) -> True
  _ -> False

controlled :: Noun.Conjunct
controlled = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)

-- | "Creature cards in your graveyard", "artifact cards and red creature cards in
-- your hand", "each Vampire creature card you own that isn't on the battlefield",
-- which is so of all these.
cards :: Oracle.Filter.Number -> Grammar Noun.Conjunct
cards number =
  let owned zone = [Filter.IsInZone zone, own]
      own = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
      zones = [(" in your graveyard", owned Zone.Graveyard), (" in your hand", owned Zone.Hand), (" in graveyards", [Filter.IsInZone Zone.Graveyard]), (away, [own])]
      away = case number of
        Oracle.Filter.Singular -> " you own that isn't on the battlefield"
        Oracle.Filter.Plural -> " you own that aren't on the battlefield"
      phrase = Noun.filtered (Noun.phrase Noun.Card number)
      described = case number of
        Oracle.Filter.Plural -> Grammar.choice [phrase, Pricing.several Noun.Card]
        Oracle.Filter.Singular -> Grammar.choice [phrase, Noun.filtered (Noun.together Noun.Card)]
      make ((f, place), qs) = Just (Noun.conjunction (Noun.conjuncts f <> qs <> place))
      match late f = do
        let fs = Noun.conjuncts f
            (place, others) = List.partition (\g -> Foldable.any (Foldable.elem g . snd) zones) fs
            (qs, named) = List.partition (\g -> (late && Oracle.Filter.isDisjunction g) || (Noun.isQualifier g && Maybe.isNothing (Noun.rank g))) others
        Just ((Noun.conjunction named, place), qs)
      -- "That's a Cleric and/or Wizard" may follow where they are.
      worded late = Grammar.partial make (match late) (Grammar.both (Grammar.both described (Grammar.choice (fmap (uncurry Grammar.exactly) zones))) (Noun.qualifiers Noun.Card number))
   in (worded False) {Grammar.render = \s f -> Grammar.render (worded False) s f <> Grammar.render (Scope.rarely (worded True)) s f}

-- | A keyword whose cost the next sentence says: "scavenge. The scavenge cost is
-- equal to its mana cost" (CR 118.9), with what is between them.
priced :: String -> Grammar Modification
priced between =
  let own =
        [ ("flashback", CostKeyword.Flashback),
          ("blitz", CostKeyword.Blitz),
          ("scavenge", CostKeyword.Scavenge),
          ("unearth", CostKeyword.Unearth),
          ("embalm", CostKeyword.Embalm),
          ("encore", CostKeyword.Encore OwnPrice.ManaCost),
          ("harmonize", CostKeyword.Harmonize),
          ("mayhem", CostKeyword.Mayhem),
          ("replicate", CostKeyword.Replicate)
        ]
      escapes = fmap (\(n, w) -> (" plus exile " <> w <> " other cards from your graveyard", CostKeyword.Escape n)) [(2, "two"), (3, "three"), (4, "four"), (5, "five")]
      costs = fmap (\(name, k) -> (name, "", k)) own <> fmap (\(more, k) -> ("escape", more, k)) escapes
      worded name whose more = name <> between <> ". " <> whose <> " " <> name <> " cost is equal to " <> more
      sentences (name, more, k) = do
        (often, whose, whichever) <-
          [ (id, "The", "its mana cost"),
            (Scope.rarely, "Its", "its mana cost"),
            (Scope.rarely, "The", "the card's mana cost"),
            (Scope.rarely, "The", "that card's mana cost")
          ]
        [often (Grammar.exactly (worded name whose (whichever <> more)) (Modification.GainKeywordAtManaCost k))]
      -- CR 118.7: a reduction of the mana cost.
      reduced (name, make, match) =
        Grammar.embed
          (Modification.GainKeyword . make . KeywordCost.ManaCostReducedBy)
          (\m -> case m of Modification.GainKeyword k | Just (KeywordCost.ManaCostReducedBy c) <- match k -> Just c; _ -> Nothing)
          (Grammar.before (worded name "Its" "its mana cost reduced by ") Cost.mana)
   in Grammar.choice
        ( Foldable.concatMap sentences costs
            -- CR 202.3.
            <> [Grammar.exactly (worded "madness" "The" "its mana cost") (Modification.GainKeyword (Keyword.Madness (KeywordCost.ManaCostReducedBy (ManaCost.MkManaCost []))))]
            <> [Grammar.exactly ("encore" <> between <> " {X}, where X is its mana value") (Modification.GainKeywordAtManaCost (CostKeyword.Encore OwnPrice.ManaValue))]
            <> fmap
              reduced
              [ ("miracle", Keyword.Miracle, \k -> case k of Keyword.Miracle c -> Just c; _ -> Nothing),
                ("foretell", Keyword.Foretell, \k -> case k of Keyword.Foretell c -> Just c; _ -> Nothing)
              ]
        )

-- | "Target instant or sorcery card in your graveyard gains flashback until end of
-- turn. The flashback cost is equal to its mana cost." "Until end of turn, each
-- creature card in your graveyard gains", and a quoted ability.
lending :: Grammar [Modification] -> Grammar [Effect]
lending quotation =
  let single = Grammar.partial (Just . pure) (\ms -> case ms of [m] -> Just m; _ -> Nothing)
      gained = Grammar.choice [Grammar.after (Grammar.partial (Just . fmap Modification.GainKeyword) (traverse Becoming.keywordOf) (Syntax.Keyword.several "and")) " until end of turn", single (priced " until end of turn")]
      each :: Grammar ObjectRef.ObjectRef
      each =
        Grammar.embed
          (\f -> ObjectRef.EachCardInGraveyard EachCardInGraveyard.MkEachCardInGraveyard {EachCardInGraveyard.graveyards = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You), EachCardInGraveyard.filter = f})
          (\r -> case r of ObjectRef.EachCardInGraveyard c | EachCardInGraveyard.graveyards c == ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You) -> Just (EachCardInGraveyard.filter c); _ -> Nothing)
          (Grammar.before "each " (Grammar.after (Grammar.choice [Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular), Noun.filtered (Noun.together Noun.Card)]) " in your graveyard"))
      target = Grammar.embed ObjectRef.InSlot (\r -> case r of ObjectRef.InSlot slot -> Just slot; _ -> Nothing) (Reference.targetCardFrom PlayerRelation.You Nothing " in your graveyard" Oracle.Filter.Singular)
      make (r, ms) = fmap (\m -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = m, ModifyTarget.ref = r, ModifyTarget.each = Nothing}) ms
      match es = do
        ms <- traverse (\e -> case e of Effect.ModifyTarget m -> Just m; _ -> Nothing) es
        r <- Maybe.listToMaybe (fmap ModifyTarget.ref ms)
        Monad.mfilter ((== es) . make) (Just (r, fmap ModifyTarget.modification ms))
   in Grammar.partial (Just . make) match $
        Grammar.choice
          [ Grammar.both (Grammar.choice [target, each]) (Grammar.before " gains " gained),
            Grammar.before "until end of turn, " (Grammar.both each (Grammar.before " gains " quotation))
          ]

-- | Spells a player casts for a time: how long, who, and which.
type Cast = ((Duration.Duration, AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef), Noun.Conjunct)

-- | "The next instant or sorcery spell you cast this turn", given the slot to
-- hold it, if one is to (CR 611.2f).
next :: Maybe SlotName.SlotName -> Grammar Cast
next slot = Grammar.before "the next " (lasting (Duration.UntilUsed slot WhileLimit.UntilEndOfTurn) (Pricing.casting Oracle.Filter.Singular thisTurn))

-- | "The next Dragon creature spell you cast", "the next noncreature spell target
-- opponent casts", this turn or later.
eventual :: Grammar Cast
eventual =
  let who = Grammar.choice [scoped " you cast" PlayerRelation.You, bearing (Grammar.before " " (Grammar.after Reference.targetPlayer " casts"))]
   in Grammar.before "the next " (lasting (Duration.UntilUsed Nothing WhileLimit.Unlimited) (Pricing.casting Oracle.Filter.Singular who))

-- | "Creature spells you cast this turn", "until your next turn, spells your
-- opponents cast".
every :: Grammar Cast
every =
  let spells who = Grammar.choice [Pricing.casting Oracle.Filter.Plural who, Grammar.both (Pricing.several Noun.Spell) who]
      -- "Spells you cast from exile this turn".
      afar =
        Grammar.partial
          (\((fs, who), from) -> Just (Noun.conjunction (fs <> from), who))
          (\(f, who) -> let (from, fs) = List.partition (\g -> Foldable.elem g (Foldable.concat Pricing.origins)) (Noun.conjuncts f) in Monad.guard (not (Foldable.null from)) *> Just ((fs, who), from))
          (Grammar.both (Grammar.both (Noun.phrase Noun.Spell Oracle.Filter.Plural) (scoped " you cast" PlayerRelation.You)) (Grammar.after Pricing.origin " this turn"))
      person = bearing (Grammar.before " " (Grammar.after Reference.thatPlayer " casts"))
      casters = Grammar.choice [scoped " you cast" PlayerRelation.You, scoped " your opponents cast" PlayerRelation.Opponent, person, bearing (Grammar.before " " (Reference.they "they cast"))]
   in Grammar.choice
        [ lasting Duration.UntilEndOfTurn (spells thisTurn),
          lasting Duration.UntilEndOfTurn afar,
          Grammar.partial (\(d, (f, who)) -> Just ((d, who), f)) (\((d, who), f) -> Just (d, (f, who))) (Grammar.both (Grammar.admitting (const (/= Duration.UntilEndOfTurn)) Time.leading) (spells casters))
        ]

lasting :: Duration.Duration -> Grammar (Noun.Conjunct, AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef) -> Grammar Cast
lasting duration = Grammar.partial (\(f, who) -> Just ((duration, who), f)) (\((d, who), f) -> Monad.guard (d == duration) *> Just (f, who))

-- | Who casts them, after what they are.
thisTurn :: Grammar (AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef)
thisTurn = Grammar.choice [scoped " you cast this turn" PlayerRelation.You, bearing (Grammar.before " " (Reference.they "they cast this turn"))]

scoped :: String -> PlayerRelation.PlayerRelation -> Grammar (AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef)
scoped literal = Grammar.exactly literal . AffectedPlayers.Scoped . PlayerScope.Related

bearing :: Grammar SlotName.SlotName -> Grammar (AffectedPlayers.AffectedPlayers PlayerRef.PlayerRef)
bearing = Grammar.embed (AffectedPlayers.Named . PlayerRef.InSlot) (\p -> case p of AffectedPlayers.Named (PlayerRef.InSlot slot) -> Just slot; _ -> Nothing)

-- | What an instruction makes so of the next spell a player casts this turn, or
-- of every one (CR 611.2a, CR 611.2f).
upcoming :: Grammar [Effect]
upcoming =
  let rule ((duration, who), e) = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = duration, AffectPlayers.players = who, AffectPlayers.effect = e}
      ruled e = case e of
        Effect.AffectPlayers a -> Just ((AffectPlayers.duration a, AffectPlayers.players a), AffectPlayers.effect a)
        _ -> Nothing
      -- One rule, of what the words before are of and the words after say.
      one :: (Noun.Conjunct -> a -> PlayerEffect.PlayerEffect) -> (PlayerEffect.PlayerEffect -> Maybe (Noun.Conjunct, a)) -> Grammar (Cast, a) -> Grammar [Effect]
      one make match =
        Grammar.embed
          (\((held, f), a) -> [rule (held, make f a)])
          (\es -> do [e] <- Just es; (held, x) <- ruled e; (f, a) <- match x; Just ((held, f), a))
      costing = one (\f x -> Pricing.modifying ((Pricing.plainly CostSubject.Spells) {Pricing.matching = f}, x)) (fmap (Bifunctor.first Pricing.matching) . Pricing.modified PlayerRelation.AnyPlayer)
      -- A number is worked out then in any case, and not again (CR 608.2h).
      change = Grammar.choice [changed, Scope.rarely (Grammar.admitting (const (Maybe.isJust . snd)) (Grammar.closed changed " as this ability resolves"))]
      changed = Pricing.change " to cast"
      lent = one PlayerEffect.SpellsYouCast (\e -> case e of PlayerEffect.SpellsYouCast f ks -> Just (f, ks); _ -> Nothing)
      hastened = one (\f () -> PlayerEffect.CastAsThoughItHadFlash f Nothing) (\e -> case e of PlayerEffect.CastAsThoughItHadFlash f _ -> Just (f, ()); _ -> Nothing)
      keywords = Syntax.Keyword.several "and"
      -- "The next instant spell and the next sorcery spell you cast this turn".
      twofold =
        Grammar.partial
          (\((fs, who), ks) -> Just (fmap (\f -> rule ((Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn, who), PlayerEffect.SpellsYouCast f ks)) fs))
          ( \es -> do
              rules <- traverse ruled es
              ((_, who), PlayerEffect.SpellsYouCast _ ks) <- Maybe.listToMaybe rules
              fs <- traverse (\(held, e) -> case e of PlayerEffect.SpellsYouCast f js | held == (Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn, who) && js == ks -> Just f; _ -> Nothing) rules
              Monad.guard (Foldable.length fs > 1) *> Just ((fs, who), ks)
          )
          (Grammar.both (Grammar.both (Grammar.admitting (const ((> 1) . Foldable.length)) (Grammar.listed "and" (Grammar.before "the next " (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Singular))))) thisTurn) (Grammar.choice [Grammar.before " have " keywords, Scope.rarely (Grammar.before " each have " keywords)]))
   in Grammar.choice
        [ costing (Grammar.both (next Nothing) (Grammar.before " costs " change)),
          costing (Grammar.both eventual (Grammar.before " costs " change)),
          costing (Grammar.both every (Grammar.before " cost " change)),
          lent (Grammar.both (next Nothing) (Grammar.before " has " keywords)),
          hastened (Grammar.both (next Nothing) (Grammar.word " can be cast as though it had flash")),
          twofold,
          uncounterable
        ]

-- | "The next spell you cast this turn can't be countered", "creature spells you
-- cast this turn can't be countered" (CR 701.6a).
uncounterable :: Grammar [Effect]
uncounterable =
  let nextSlot = SlotName.MkSlotName (Text.pack "nextSpell")
      you = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You)
      yours = Filter.HeldBy Holder.Caster (ControllerRelation.Related PlayerRelation.You)
      rule duration who e = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = duration, AffectPlayers.players = who, AffectPlayers.effect = e}
      kept f = rule Duration.UntilEndOfTurn (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)) (PlayerEffect.CantBeCountered CounterProhibition.MkCounterProhibition {CounterProhibition.countered = f, CounterProhibition.counterers = Filter.And []})
      -- The rule that counts it gives it nothing itself.
      single slot (who, f) = [rule (Duration.UntilUsed (Just slot) WhileLimit.UntilEndOfTurn) who (PlayerEffect.SpellsYouCast f []), kept (Filter.IsBound slot)]
      whole f = [kept (Noun.conjunction (yours : Noun.conjuncts f))]
      said :: Grammar Cast
      said = Grammar.after (next (Just nextSlot)) " can't be countered"
      one :: Grammar [Effect]
      one =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens said,
            Grammar.parse = \s t -> fmap (\(((_, who), f), after, rest) -> (single nextSlot (who, f), after, rest)) (Grammar.parse said s t),
            Grammar.render = \s es -> case es of
              [Effect.AffectPlayers a, _]
                | Duration.UntilUsed (Just slot) WhileLimit.UntilEndOfTurn <- AffectPlayers.duration a,
                  PlayerEffect.SpellsYouCast f [] <- AffectPlayers.effect a,
                  es == single slot (AffectPlayers.players a, f) ->
                    Grammar.render said s ((Duration.UntilUsed (Just nextSlot) WhileLimit.UntilEndOfTurn, AffectPlayers.players a), f)
              _ -> []
          }
   in Grammar.choice
        [ one,
          Grammar.embed
            whole
            ( \es -> do
                [Effect.AffectPlayers a] <- Just es
                PlayerEffect.CantBeCountered c <- Just (AffectPlayers.effect a)
                Just (Noun.conjunction (List.delete yours (Noun.conjuncts (CounterProhibition.countered c))))
            )
            (Grammar.partial (\((duration, who), f) -> Monad.guard ((duration, who) == (Duration.UntilEndOfTurn, you)) *> Just f) (\f -> Just ((Duration.UntilEndOfTurn, you), f)) (Grammar.after every " can't be countered"))
        ]

-- | "Copy the next instant or sorcery spell you cast this turn when you cast it",
-- as another way to say "when you next cast an instant or sorcery spell this turn,
-- copy that spell", which the grammar given reads (CR 603.7b).
copied :: Grammar a -> Grammar a
copied g =
  let copy = Text.pack "copy the next "
      soon = Text.pack " you cast this turn when you cast it"
      when_ article = Text.pack ("when you next cast " <> article)
      then_ = Text.pack " this turn, copy that spell"
      articles = ["a ", "an "]
      -- The words between the two given, and those after the second.
      within from to t = do
        rest <- Text.stripPrefix from t
        let (inner, more) = Text.breakOn to rest
        fmap ((,) inner) (Text.stripPrefix to more)
      freely s = s {Scope.wanted = Nothing, Scope.aimed = Nothing}
      again s after = after {Scope.wanted = Scope.wanted s, Scope.aimed = Scope.aimed s}
   in Scope.rarely
        Grammar.MkGrammar
          { Grammar.opens = Grammar.verbatim "copy the next ",
            Grammar.parse = \s t -> do
              (spell, rest) <- Attempt.at t (foldMap pure (within copy soon t))
              article <- Attempt.each articles
              Grammar.parse g s (when_ article <> spell <> then_ <> rest),
            Grammar.render = \s a -> do
              (t, after) <- Grammar.render g (freely s) a
              article <- articles
              (spell, rest) <- foldMap pure (within (when_ article) then_ t)
              [(copy <> spell <> soon <> rest, again s after)]
          }
