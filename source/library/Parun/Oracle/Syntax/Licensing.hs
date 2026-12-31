{-# LANGUAGE Safe #-}

-- A rule for what may be cast or played, and what else is so of what is cast or
-- played "this way" (CR 607.2h, CR 611.3d): "If you do, it gains ...", "When you
-- do, ...".
module Parun.Oracle.Syntax.Licensing where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Befalling as Befalling
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

type Grammar = Reference.Grammar

type Ability = GrantedAbility.GrantedAbility Card.Card

type Rules = [PlayerStaticAbility.PlayerStaticAbility]

-- | What the last of some rules opens, where it opens a zone.
opening :: Rules -> Maybe CastFromZone.CastFromZone
opening rs = case fmap (PlayerStaticAbility.effect . snd) (List.unsnoc rs) of
  Just (PlayerEffect.CastFrom c) -> Just c
  _ -> Nothing

-- | "You may cast creature spells from the top of your library. If you cast a
-- creature spell this way, it gains haste until end of turn", without its period.
changing :: Grammar [Modification.Modification Ability] -> Grammar (Rules, Static.Statics)
changing quotation =
  let make (duration, ms) = fmap (\some -> mempty {Static.changes = [Static.while (Affected.PlayedThisWay duration) Nothing some]}) (NonEmpty.nonEmpty ms)
      match x = case Static.changes x of
        [a] | Affected.PlayedThisWay duration <- StaticAbility.affected a -> Monad.mfilter ((== Just x) . make) (Just (duration, Foldable.toList (StaticAbility.modifications a)))
        _ -> Nothing
      -- "A creature spell" is any of them.
      creatures c = CastFromZone.verb c == PermissionVerb.Cast && Foldable.elem (Filter.HasCardType CardType.Creature) (Noun.conjuncts (CastFromZone.matching c))
      gained = Grammar.partial (\(ms, duration) -> Just (duration, ms)) (\(duration, ms) -> Just (ms, duration)) (Grammar.both (Grammar.before "it gains " (Becoming.granted quotation)) (Grammar.choice [Grammar.exactly "" Duration.Indefinite, Grammar.exactly " until end of turn" Duration.UntilEndOfTurn]))
      becoming = Grammar.partial (Just . (,) Duration.Perpetual) (\(duration, ms) -> Monad.guard (duration == Duration.Perpetual) *> Just ms) (Grammar.before "it perpetually becomes " (Becoming.described quotation Count.amount Oracle.Filter.Singular))
      openings =
        [ (const True, ". if you do, "),
          (creatures, ". if you cast a creature spell this way, ")
        ]
      said (admits, words_) = Grammar.admitting (\_ (rs, _) -> Foldable.any admits (opening rs)) (Grammar.both Casting.rules (Grammar.before words_ (Grammar.partial make match (Grammar.choice [gained, becoming]))))
   in Grammar.whereSaid [", it gains ", ", it perpetually becomes "] (Grammar.choice (fmap said openings))

-- | "Once each turn, you may play a historic land or cast a historic spell from
-- the top of your library. When you do, create a Food token", its period
-- included, given how what a trigger does is read.
triggering :: Grammar Quotation.Payload -> Grammar (Rules, TriggeredAbility.TriggeredAbility Card.Card Ability)
triggering payload =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      cast f = TriggerCondition.SpellCast (SpellCast.matching f) {SpellCast.thisWay = True}
      either_ relation f = TriggerCondition.AnyOf [TriggerCondition.PlayerPlaysLand PlaysLand.MkPlaysLand {PlaysLand.player = relation, PlaysLand.from = Nothing, PlaysLand.filter = Filter.And [], PlaysLand.thisWay = True}, cast f]
      kind c = case c of
        TriggerCondition.SpellCast t | ActingPermanent.Matching f <- SpellCast.spell t -> Just (Noun.conjunction (List.delete yours (Noun.conjuncts f)))
        _ -> Nothing
      event =
        Grammar.choice
          [ Grammar.exactly "you do" (either_ PlayerRelation.You yours),
            Befalling.befalling (Grammar.exactly "they do" (either_ PlayerRelation.AnyPlayer (Filter.And []))),
            Befalling.noting (\s -> s {Scope.called = [], Scope.plural = False}) . Befalling.about [Trigger.castSpell] $
              Grammar.embed (\f -> cast (Noun.conjunction (yours : Noun.conjuncts f))) kind (Grammar.before "you cast " (Grammar.after (Cost.articled Noun.Spell) " this way"))
          ]
      entered = Reference.noting (\_ s -> s {Scope.announced = False, Scope.responding = True})
      ability = Grammar.embed (uncurry Quotation.triggering) (\t -> Just (TriggeredAbility.condition t, TriggeredAbility.modal t)) (Grammar.both (entered (Grammar.after event ", ")) payload)
   in Grammar.mentioning ". when " (Grammar.admitting (const (Foldable.any (const True) . opening . fst)) (Grammar.both Casting.rules (Grammar.before ". when " ability)))
