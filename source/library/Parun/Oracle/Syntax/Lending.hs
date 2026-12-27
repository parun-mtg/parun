{-# LANGUAGE Safe #-}

-- What spells and cards outside the battlefield are given (CR 109.2a, CR
-- 109.2b): "creature spells you cast have convoke", "each creature card in your
-- graveyard has scavenge. The scavenge cost is equal to its mana cost", "the
-- next spell you cast this turn has cascade".
module Parun.Oracle.Syntax.Lending where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OwnPrice as OwnPrice
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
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
      plain = Grammar.choice [body Oracle.Filter.Plural " have ", body Oracle.Filter.Singular " has "]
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
   in case number of
        Oracle.Filter.Plural -> Grammar.choice [priced_ Pricing.spells, always (cards number)]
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
-- your hand".
cards :: Oracle.Filter.Number -> Grammar Noun.Conjunct
cards number =
  let owned zone = [Filter.IsInZone zone, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)]
      zones = [(" in your graveyard", owned Zone.Graveyard), (" in your hand", owned Zone.Hand), (" in graveyards", [Filter.IsInZone Zone.Graveyard])]
      phrase = Noun.filtered (Noun.phrase Noun.Card number)
      described = case number of
        Oracle.Filter.Plural -> Grammar.choice [phrase, Pricing.several Noun.Card]
        Oracle.Filter.Singular -> Grammar.choice [phrase, Noun.filtered (Noun.together Noun.Card)]
      make ((f, place), qs) = Just (Noun.conjunction (Noun.conjuncts f <> qs <> place))
      match f = do
        let fs = Noun.conjuncts f
            (place, others) = List.partition (\g -> Foldable.any (Foldable.elem g . snd) zones) fs
            (qs, named) = List.partition (\g -> Noun.isQualifier g && Maybe.isNothing (Noun.rank g)) others
        Just ((Noun.conjunction named, place), qs)
   in Grammar.partial make match (Grammar.both (Grammar.both described (Grammar.choice (fmap (uncurry Grammar.exactly) zones))) (Noun.qualifiers Noun.Card number))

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
            <> [Grammar.exactly ("encore" <> between <> " {X}, where X is its mana value") (Modification.GainKeywordAtManaCost (CostKeyword.Encore OwnPrice.ManaValue))]
            <> fmap
              reduced
              [ ("miracle", Keyword.Miracle, \k -> case k of Keyword.Miracle c -> Just c; _ -> Nothing),
                ("foretell", Keyword.Foretell, \k -> case k of Keyword.Foretell c -> Just c; _ -> Nothing)
              ]
        )

-- | "Target instant or sorcery card in your graveyard gains flashback until end of
-- turn. The flashback cost is equal to its mana cost."
lending :: Grammar [Effect]
lending =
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
   in Grammar.partial (Just . make) match (Grammar.both (Grammar.choice [target, each]) (Grammar.before " gains " gained))

-- | "The next spell you cast this turn has cascade" (CR 611.2f).
next :: Grammar Effect
next =
  let make (f, ks) = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilUsed Nothing, AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You), AffectPlayers.effect = PlayerEffect.SpellsYouCast f ks}
      match e = case e of
        Effect.AffectPlayers a | PlayerEffect.SpellsYouCast f ks <- AffectPlayers.effect a, make (f, ks) == e -> Just (f, ks)
        _ -> Nothing
   in Grammar.partial
        (Just . make)
        match
        (Grammar.both (Grammar.before "the next " (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Singular))) (Grammar.before " you cast this turn has " (Syntax.Keyword.several "and")))
