{-# LANGUAGE Safe #-}

-- Mana an instruction adds (CR 106.4).
module Parun.Oracle.Syntax.Mana where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Spending as Spending
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaAmong as ManaAmong
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "Until end of turn, you don't lose this mana as steps and phases end" (CR
-- 500.5), after what adds it.
lasting :: Grammar [Effect] -> Grammar [Effect]
lasting g =
  let marks e = case e of
        Effect.AddMana a -> [ManaAddition.retention a]
        _ -> []
      marked r e = case e of
        Effect.AddMana a -> Effect.AddMana a {ManaAddition.retention = r}
        _ -> e
      kept =
        Grammar.choice
          [ Grammar.exactly ". until end of turn, you don't lose this mana as steps and phases end" ManaRetention.UntilEndOfTurn,
            Grammar.exactly ". until end of combat, you don't lose this mana as steps end" ManaRetention.UntilEndOfCombat
          ]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            now@(es, after, rest) <- Grammar.parse g s t
            pure now <> do
              Monad.guard (not (Foldable.null (Foldable.concatMap marks es)))
              (r, final, end) <- Grammar.parse kept after rest
              pure (fmap (marked r) es, final, end),
          Grammar.render = \s es -> case ListUtils.nubOrd (Foldable.concatMap marks es) of
            [r] | r /= ManaRetention.Ordinary -> do
              (t1, s1) <- Grammar.render g s (fmap (marked ManaRetention.Ordinary) es)
              (t2, s2) <- Grammar.render kept s1 r
              pure (t1 <> t2, s2)
            _ -> Grammar.render g s es
        }

-- | Instructions, and what the mana they add may be spent on: "Add {R}. Spend
-- this mana only to cast creature spells" (CR 106.6).
earmarking :: Grammar [Effect] -> Grammar [Effect]
earmarking g =
  let marks e = case e of
        Effect.AddMana a -> [ManaAddition.restriction a]
        _ -> []
      marked r e = case e of
        Effect.AddMana a -> Effect.AddMana a {ManaAddition.restriction = r}
        _ -> e
      earmark = Grammar.before ". " Spending.restriction
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            now@(es, after, rest) <- Grammar.parse g s t
            let held = Foldable.concatMap marks es
            pure now <> do
              Monad.guard (not (Foldable.null held) && Foldable.all Maybe.isNothing held)
              (r, final, end) <- Grammar.parse earmark after rest
              pure (fmap (marked (Just r)) es, final, end),
          Grammar.render = \s es -> case ListUtils.nubOrd (Foldable.concatMap marks es) of
            [Just r] -> do
              (t1, s1) <- Grammar.render g s (fmap (marked Nothing) es)
              (t2, s2) <- Grammar.render earmark s1 r
              pure (t1 <> t2, s2)
            _ -> Grammar.render g s es
        }

-- | "Add {G}{G}", "add one mana of any color" (CR 106.4).
mana :: Grammar [Effect]
mana =
  let add n production =
        Effect.AddMana
          ManaAddition.MkManaAddition
            { ManaAddition.player = Reference.you,
              ManaAddition.production = production,
              ManaAddition.count = n,
              ManaAddition.retention = ManaRetention.Ordinary,
              ManaAddition.restriction = Nothing,
              ManaAddition.rider = Nothing,
              ManaAddition.whenSpent = Nothing,
              ManaAddition.choosesColor = False
            }
      types = ManaType.Colorless : fmap ManaType.Colored [minBound .. maxBound :: Color.Color]
      symbol = Grammar.spelled (fmap (\t -> (Cost.braced (Cost.manaType t), t)) types)
      typed :: Grammar Effect
      typed =
        Grammar.embed
          (add (Quantity.Literal 1) . ManaProduction.OfType)
          (\e -> case e of Effect.AddMana a | ManaProduction.OfType t <- ManaAddition.production a -> Just t; _ -> Nothing)
          symbol
      -- Chosen as it is added, but for an activated ability's ('Parun.Oracle.Syntax.Effect.ofMana').
      eitherKind :: Grammar Effect
      eitherKind = Grammar.partial (Just . add (Quantity.Literal 1)) (\e -> case e of Effect.AddMana a | e == add (Quantity.Literal 1) (ManaAddition.production a) -> Just (ManaAddition.production a); _ -> Nothing) (Grammar.admitting (\s _ -> not (Scope.modes s)) (among ColorSpread.OneColor (Grammar.listed "or" symbol)))
      mixed :: Grammar Effect
      mixed =
        Grammar.embed
          (uncurry add)
          (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a, ManaAddition.production a); _ -> Nothing)
          (Grammar.both (Grammar.after (Grammar.choice [Number.literal Number.several, Number.x]) " mana in any combination of ") (among ColorSpread.AnyCombination (Grammar.listed "and/or" symbol)))
      among :: ColorSpread.ColorSpread -> Grammar [ManaType.ManaType] -> Grammar ManaProduction.ManaProduction
      among spread =
        Grammar.partial
          (\ts -> Monad.guard (Foldable.length ts > 1) *> Just (ManaProduction.OneOf ManaAmong.MkManaAmong {ManaAmong.types = Set.fromList ts, ManaAmong.spread = spread}))
          (\p -> case p of ManaProduction.OneOf m | ManaAmong.spread m == spread -> Just (inOrder (Set.toList (ManaAmong.types m))); _ -> Nothing)
      inOrder ts = maybe ts (fmap ManaType.Colored) (Oracle.Filter.colorOrder =<< traverse (\t -> case t of ManaType.Colored c -> Just c; ManaType.Colorless -> Nothing) ts)
      ofChosen =
        Grammar.choice
          [ Noun.having (Set.member Scope.Color) (Grammar.exactly "one mana of the chosen color" ManaProduction.Chosen),
            Noun.having (Set.member Scope.Colors) (Grammar.exactly "one mana of a chosen color" ManaProduction.Chosen)
          ]
      counted production suffix =
        Grammar.embed
          (\n -> add n production)
          (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a); _ -> Nothing)
          (Grammar.after (Grammar.choice [Number.literal Number.several, Number.x]) suffix)
      dyed :: Grammar Effect
      dyed = Noun.having (Set.member Scope.Color) (counted ManaProduction.Chosen " mana of the chosen color")
      -- What a land was tapped for has more added to it (CR 605.4a).
      tapped s = Foldable.elem Trigger.manaSource (Scope.befallen s)
      produced :: Grammar Effect
      produced =
        Grammar.embed
          (const (add (Quantity.Literal 1) ManaProduction.ProducedByTapped))
          (const (Just Trigger.manaSource))
          (Grammar.before "one mana of any type " (Grammar.after (Grammar.admitting (const (== Trigger.manaSource)) Reference.that) " produced"))
      measured :: String -> Grammar Effect
      measured literal = Grammar.embed (uncurry (flip add)) (\e -> case e of Effect.AddMana a -> Just (ManaAddition.production a, ManaAddition.count a); _ -> Nothing) (Grammar.both (Grammar.before literal (Grammar.embed ManaProduction.OfType (\p -> case p of ManaProduction.OfType t -> Just t; _ -> Nothing) symbol)) (Grammar.before " equal to " Count.amount))
      amounts :: Grammar [Effect]
      amounts =
        Grammar.choice
          [ Grammar.separated (Grammar.word "") typed,
            Grammar.only (Count.scaledBy (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a, e); _ -> Nothing) (\n e -> case e of Effect.AddMana a -> Effect.AddMana a {ManaAddition.count = n}; _ -> e) (Grammar.choice [typed, Scope.rarely (Grammar.before "an additional " typed), dyed])),
            -- "Add an amount of {G} equal to ~'s power."
            Grammar.only (measured "an amount of "),
            picking (Grammar.choice [Grammar.separated (Grammar.word "") (Grammar.embed ManaProduction.OfType (\p -> case p of ManaProduction.OfType t -> Just t; _ -> Nothing) symbol), Grammar.partial (Just . pure) (\ps -> case ps of [p] -> Just p; _ -> Nothing) ofChosen]) (fmap (add (Quantity.Literal 1))) (const Just),
            -- "Add X {G} or X {W}".
            picking (Grammar.both (Grammar.after Number.x " ") symbol) (\(n, t) -> [add n (ManaProduction.OfType t)]) (\es ps -> case (es, ps) of ([Effect.AddMana a], [ManaProduction.OfType t]) -> Just (ManaAddition.count a, t); _ -> Nothing),
            Grammar.only (Grammar.embed (add (Quantity.Literal 1)) (\e -> case e of Effect.AddMana a -> Just (ManaAddition.production a); _ -> Nothing) ofChosen),
            Grammar.only dyed,
            Grammar.only eitherKind,
            Grammar.only mixed,
            Grammar.only (Grammar.embed (uncurry add) (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a, ManaAddition.production a); _ -> Nothing) (Grammar.both (Grammar.after (Number.thatMuch "that much") " ") (Grammar.embed ManaProduction.OfType (\p -> case p of ManaProduction.OfType t -> Just t; _ -> Nothing) symbol))),
            Grammar.only (Grammar.exactly "one mana of any color" (add (Quantity.Literal 1) (ManaProduction.AnyColor ColorSpread.OneColor))),
            -- "One mana of any color for each charge counter removed this way".
            Grammar.only (Grammar.embed (\n -> add n (ManaProduction.AnyColor ColorSpread.AnyCombination)) (\e -> case e of Effect.AddMana a -> Monad.mfilter (\n -> case n of Quantity.Literal _ -> False; _ -> True) (Just (ManaAddition.count a)); _ -> Nothing) (Grammar.before "one mana of any color for each " (Count.counting Oracle.Filter.Singular))),
            -- CR 903.4.
            Grammar.only (Grammar.exactly "one mana of any color in your commander's color identity" (add (Quantity.Literal 1) ManaProduction.InCommanderIdentity)),
            Grammar.only (counted (ManaProduction.AnyColor ColorSpread.OneColor) " mana of any one color"),
            Grammar.only (counted (ManaProduction.AnyColor ColorSpread.AnyCombination) " mana in any combination of colors"),
            Grammar.only produced
          ]
      more = Grammar.choice [Grammar.admitting (\s _ -> tapped s) (Grammar.choice [Grammar.before "an additional " amounts, Grammar.only (measured "an additional amount of ")]), again, amounts]
      -- The color the source chose, which the event was of.
      again :: Grammar [Effect]
      again = Grammar.before "an additional " (Grammar.only (Noun.having (Set.member Scope.Color) (Grammar.exactly "one mana of that color" (add (Quantity.Literal 1) ManaProduction.Chosen))))
      -- "Its controller adds", of nobody but the player the event names.
      by (who, es) = traverse (\e -> case e of Effect.AddMana a | ManaAddition.player a == Reference.you -> Just (Effect.AddMana a {ManaAddition.player = who}); _ -> Nothing) es
      whose es = case es of
        Effect.AddMana a : _ | who <- ManaAddition.player a, who /= Reference.you -> fmap ((,) who) (traverse (yours who) es)
        _ -> Nothing
      yours who e = case e of
        Effect.AddMana a | ManaAddition.player a == who -> Just (Effect.AddMana a {ManaAddition.player = Reference.you})
        _ -> Nothing
   in Grammar.choice
        [ Grammar.before "add " more,
          Grammar.partial by whose (Grammar.both (Grammar.after (Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing) Reference.targetPlayer) " adds ") more),
          Grammar.partial by whose (Grammar.both (Grammar.after (Grammar.admitting (\s who -> tapped s || who == PlayerRef.InSlot Trigger.thatPlayer) Reference.player) " adds ") more)
        ]

-- | The mana one mode adds of an "or" of several (CR 106.4): the scope says
-- which when parsing, and what the other modes add when rendering, which is
-- asked for with what this one does.
picking :: Grammar a -> (a -> [Effect]) -> ([Effect] -> [ManaProduction.ManaProduction] -> Maybe a) -> Grammar [Effect]
picking g make match =
  let options = Grammar.listed "or" g
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens options,
          Grammar.parse = \s t -> do
            (i, n) <- foldMap pure (Scope.picked s)
            (choices, after, rest) <- Grammar.parse options s t
            Monad.guard (List.genericLength choices == n)
            kind <- Attempt.each (take 1 (List.genericDrop i choices))
            pure (make kind, after, rest),
          Grammar.render = \s es -> do
            choices <- foldMap pure (traverse (match es) (Scope.offered s))
            Monad.guard (Foldable.elem es (fmap make choices))
            Grammar.render options s choices
        }

-- | "For each color among permanents you control, add one mana of that color"
-- (CR 106.1b).
hued :: Grammar Effect
hued =
  let make f =
        Effect.AddMana
          ManaAddition.MkManaAddition
            { ManaAddition.player = Reference.you,
              ManaAddition.production = ManaProduction.ColorAmong ColorAmong.MkColorAmong {ColorAmong.among = f, ColorAmong.spread = Nothing},
              ManaAddition.count = Quantity.Literal 1,
              ManaAddition.retention = ManaRetention.Ordinary,
              ManaAddition.restriction = Nothing,
              ManaAddition.rider = Nothing,
              ManaAddition.whenSpent = Nothing,
              ManaAddition.choosesColor = False
            }
      match e = case e of
        Effect.AddMana a | ManaProduction.ColorAmong hues <- ManaAddition.production a -> let f = ColorAmong.among hues in Monad.guard (make f == e) *> Just f
        _ -> Nothing
      -- What is in a zone, which no word says.
      lying zone = Grammar.partial (\f -> Just (Noun.conjunction (Filter.IsInZone zone : Noun.conjuncts f))) (\f -> let fs = Noun.conjuncts f in Monad.guard (Foldable.elem (Filter.IsInZone zone) fs) *> Just (Noun.conjunction (List.delete (Filter.IsInZone zone) fs)))
      among = Grammar.choice [lying Zone.Battlefield (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)), lying Zone.Exile (Grammar.embed (const Exiled.materials) (const (Just ())) (Grammar.before "the " (Exiled.crafted Oracle.Filter.Plural)))]
   in Grammar.embed make match (Grammar.before "for each color among " (Grammar.after among ", add one mana of that color"))
