{-# LANGUAGE Safe #-}

-- What players can't do, as a rule (CR 604.1) or for a time (CR 611.2): "players
-- can't gain life", "target player can't cast spells this turn".
module Parun.Oracle.Syntax.Forbidding where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.CantSearchLibraries as CantSearchLibraries
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.LimitedAct as LimitedAct
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope

type Grammar = Reference.Grammar

-- | What some players are said not to do, their verb with it.
act :: Grammar PlayerEffect.PlayerEffect
act =
  let anyone = PlayerScope.Related PlayerRelation.AnyPlayer
      limited kind n = PlayerEffect.Cant (ForbiddenAct.MoreThanEachTurn kind n)
      spells = Grammar.admitting (const (/= Filter.And [])) (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))
      matching = Grammar.embed (\f -> PlayerEffect.CantCastMatching f Nothing) (\e -> case e of PlayerEffect.CantCastMatching f _ -> Just f; _ -> Nothing) (Grammar.before "cast " spells)
      -- CR 601.2i.
      casting = Grammar.embed (\(n, f) -> PlayerEffect.CantCastMoreThan f (Integer.toNaturalSaturating n) CastsCounted.EachTurn) (\e -> case e of PlayerEffect.CantCastMoreThan f n _ -> Just (toInteger n, f); _ -> Nothing) (Grammar.before "cast more than " (Grammar.after counted " each turn"))
      counted = Grammar.choice [Grammar.both (Grammar.exactly "one " 1) (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Singular)), Grammar.both (Grammar.after Number.several " ") (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural))]
      cant =
        Grammar.choice
          [ Grammar.exactly "gain life" (PlayerEffect.Cant ForbiddenAct.GainLife),
            Grammar.exactly "cast spells" PlayerEffect.CantCastSpells,
            matching,
            casting,
            Grammar.exactly "play lands" (PlayerEffect.CantPlayLands (Filter.And [])),
            Grammar.exactly "draw cards" (limited LimitedAct.Draw 0),
            Grammar.exactly "draw more than one card each turn" (limited LimitedAct.Draw 1),
            Grammar.exactly "venture into the dungeon more than once each turn" (limited LimitedAct.Venture 1),
            Grammar.exactly "search libraries" (PlayerEffect.CantSearchLibraries CantSearchLibraries.MkCantSearchLibraries {CantSearchLibraries.library = anyone, CantSearchLibraries.cause = anyone, CantSearchLibraries.price = Nothing}),
            Grammar.exactly "win the game" (PlayerEffect.Precluded GameOutcome.Win),
            Grammar.exactly "lose the game" (PlayerEffect.Precluded GameOutcome.Lose)
          ]
   in Grammar.before "can't " cant

-- | Players by how they are related to you.
whoever :: Grammar PlayerRelation.PlayerRelation
whoever =
  Grammar.choice
    [ together,
      Scope.rarely (Grammar.exactly "each opponent" PlayerRelation.Opponent),
      Scope.rarely (Grammar.exactly "opponents" PlayerRelation.Opponent),
      Scope.rarely (Grammar.exactly "each player" PlayerRelation.AnyPlayer)
    ]

-- | 'whoever', of whom a verb is said as of several.
together :: Grammar PlayerRelation.PlayerRelation
together =
  Grammar.choice
    [ Grammar.exactly "your opponents" PlayerRelation.Opponent,
      Grammar.exactly "players" PlayerRelation.AnyPlayer,
      Grammar.exactly "you" PlayerRelation.You
    ]

-- | "Your life total can't change" (CR 119.7, CR 119.8).
unchanging :: Grammar [PlayerEffect.PlayerEffect]
unchanging = Grammar.exactly "your life total can't change" [PlayerEffect.Cant ForbiddenAct.GainLife, PlayerEffect.Cant (ForbiddenAct.LoseLife Nothing)]

-- | What a rule keeps from you or a spell: "you don't lose the game for having 0
-- or less life" (CR 704.5a), "you don't lose unspent red mana as steps and phases
-- end" (CR 500.5), "creature spells you control can't be countered" (CR 701.6a).
kept :: Grammar (PlayerRelation.PlayerRelation, PlayerEffect.PlayerEffect)
kept =
  let yours = Grammar.partial (Just . (,) PlayerRelation.You) (\(who, e) -> Monad.guard (who == PlayerRelation.You) *> Just e)
      unspent c = PlayerEffect.DontLoseUnspentMana (ManaFilter.OfType (ManaType.Colored c)) Nothing
   in Grammar.choice
        [ yours (Grammar.exactly "you don't lose the game for having 0 or less life" (PlayerEffect.Precluded GameOutcome.LoseForZeroLife)),
          yours (Grammar.spelled (fmap (\c -> (Text.pack "you don't lose unspent " <> Oracle.Filter.color c <> Text.pack " mana as steps and phases end", unspent c)) Color.five)),
          uncounterable "can't be countered"
        ]

-- | Spells no spell or ability counters (CR 701.6a), yours or any player's.
uncounterable :: String -> Grammar (PlayerRelation.PlayerRelation, PlayerEffect.PlayerEffect)
uncounterable literal =
  let spell = Filter.Not Filter.IsAbility
      make (fs, who) =
        let -- What only says what a spell is not would be so of an ability.
            loose = Foldable.all (\g -> case g of Filter.Not _ -> True; _ -> False) fs
            f = Noun.conjunction ((Monad.guard loose *> [spell]) <> fs)
         in (who, PlayerEffect.CantBeCountered CounterProhibition.MkCounterProhibition {CounterProhibition.countered = f, CounterProhibition.counterers = Filter.And []})
      match (who, e) = case e of
        PlayerEffect.CantBeCountered c -> Just (List.delete spell (Noun.conjuncts (CounterProhibition.countered c)), who)
        _ -> Nothing
      whose = Grammar.choice [Grammar.exactly " you control " PlayerRelation.You, Grammar.exactly " " PlayerRelation.AnyPlayer]
   in Grammar.embed make match (Grammar.after (Grammar.both (Noun.phrase Noun.Spell Oracle.Filter.Plural) whose) literal)
