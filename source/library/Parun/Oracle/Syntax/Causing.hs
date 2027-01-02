{-# LANGUAGE Safe #-}

-- Rules for how often abilities trigger (CR 603.2d): "if a creature dying causes
-- a triggered ability of a permanent you control to trigger, that ability
-- triggers an additional time", "creatures entering don't cause abilities to
-- trigger".
module Parun.Oracle.Syntax.Causing where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Types.BearersTrigger as BearersTrigger
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Rule = PlayerStaticAbility.PlayerStaticAbility

-- | Whom a rule binds, and what it says for them.
type Bound = (PlayerRelation.PlayerRelation, PlayerEffect.PlayerEffect)

-- | One sentence, a rule for each thing it says happens: "creatures entering or
-- dying don't cause abilities to trigger" is two.
rules :: Grammar [Rule]
rules =
  let make (gate, bound) = fmap (\(relation, effect) -> (Static.binding relation effect) {PlayerStaticAbility.condition = gate}) bound
      match rs = do
        gate <- fmap PlayerStaticAbility.condition (Maybe.listToMaybe rs)
        bound <- traverse (\r -> fmap (\relation -> (relation, PlayerStaticAbility.effect r)) (Static.whomever r)) rs
        Monad.guard (make (gate, bound) == rs) *> Just (gate, bound)
      one = Grammar.partial (Just . pure) (\bound -> case bound of [b] -> Just b; _ -> Nothing)
      gated =
        Grammar.choice
          [ Grammar.exactly "" Nothing,
            Grammar.partial (\g -> case g of Static.While c -> Just (Just c); _ -> Nothing) (fmap Static.While) Static.opening
          ]
      -- "Triggers while you control six or more Shrines".
      during = Grammar.partial (\(b, c) -> Just (Just c, [b])) (\(gate, bound) -> case bound of [b] -> fmap ((,) b) gate; _ -> Nothing)
      -- CR 603.2d.
      again = Grammar.choice [Grammar.word ", that ability triggers an additional time", Grammar.word ", it triggers an additional time"]
      closed_ g = Grammar.partial (Just . fst) (\a -> Just (a, ())) (Grammar.both g again)
      borne = Grammar.before "if a triggered ability of " (Grammar.after bearing " triggers")
   in Grammar.mentioning " trigger" . Grammar.embed make match $
        Grammar.choice
          [ Grammar.both gated (Grammar.choice [closed_ caused, one (closed_ borne), silent]),
            during (closed_ (Grammar.both borne (Grammar.before " while " Condition.condition)))
          ]

-- | Whose abilities trigger again, whatever for: "another Wizard you control".
-- Card data says who controls them by whom the rule is for.
bearing :: Grammar Bound
bearing =
  let make f = fmap (\rest -> (PlayerRelation.You, PlayerEffect.BearersTrigger BearersTrigger.MkBearersTrigger {BearersTrigger.bearers = standing rest, BearersTrigger.abilities = Nothing, BearersTrigger.triggering = EntryTriggering.AnAdditionalTime})) (without yours f)
      match b = case b of
        (PlayerRelation.You, PlayerEffect.BearersTrigger r) | Maybe.isNothing (BearersTrigger.abilities r), BearersTrigger.triggering r == EntryTriggering.AnAdditionalTime -> Just (with yours (anywhere (BearersTrigger.bearers r)))
        _ -> Nothing
   in Grammar.partial make match (Syntax.Cost.articled Noun.Permanent)

-- | "If a creature entering causes a triggered ability of a permanent you control
-- to trigger".
caused :: Grammar [Bound]
caused =
  let make (event, f) = Monad.guard (Foldable.elem yours (Noun.conjuncts f)) *> Just (fmap (triggering PlayerRelation.You (standing f) EntryTriggering.AnAdditionalTime) event)
      match bound = do
        (_, _, f, _) <- Maybe.listToMaybe bound >>= untriggering
        event <- traverse (untriggering Monad.>=> \(relation, happened, g, times) -> Monad.guard (relation == PlayerRelation.You && g == f && times == EntryTriggering.AnAdditionalTime) *> Just happened) bound
        Just (event, anywhere f)
   in Grammar.partial make match (Grammar.both (Grammar.before "if " (Grammar.after happening " causes a triggered ability of ")) (Grammar.after (Syntax.Cost.articled Noun.Permanent) " to trigger"))

-- | "Creatures entering don't cause abilities to trigger", or "abilities of
-- permanents your opponents control".
silent :: Grammar [Bound]
silent =
  let others = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      everyone = (PlayerRelation.AnyPlayer, Filter.And [])
      -- A rule for each opponent is about what that player controls.
      theirs =
        Grammar.partial
          (fmap (\rest -> (PlayerRelation.Opponent, standing (with yours rest))) . without others)
          (\(relation, f) -> Monad.guard (relation == PlayerRelation.Opponent) *> fmap (with others) (without yours (anywhere f)))
          (Grammar.before " of " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)))
      make (event, (relation, f)) = fmap (triggering relation f EntryTriggering.NoTrigger) event
      match bound = do
        (relation, _, f, _) <- Maybe.listToMaybe bound >>= untriggering
        event <- traverse (fmap (\(_, happened, _, _) -> happened) . untriggering) bound
        Monad.guard (make (event, (relation, f)) == bound) *> Just (event, (relation, f))
   in Grammar.partial (Just . make) match $
        Grammar.both
          (Grammar.after (befalling (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))) " don't cause abilities")
          (Grammar.after (Grammar.choice [Grammar.exactly "" everyone, theirs]) " to trigger")

-- | What happens to what, as a rule about it has it.
type Happening = (Noun.Conjunct, TriggeringMove.TriggeringMove)

triggering :: PlayerRelation.PlayerRelation -> Noun.Conjunct -> EntryTriggering.EntryTriggering -> Happening -> Bound
triggering relation bearers times (entrants, move) = (relation, PlayerEffect.EntriesTrigger EntriesTrigger.MkEntriesTrigger {EntriesTrigger.entrants = entrants, EntriesTrigger.bearers = bearers, EntriesTrigger.move = move, EntriesTrigger.triggering = times, EntriesTrigger.tapping = Nothing})

untriggering :: Bound -> Maybe (PlayerRelation.PlayerRelation, Happening, Noun.Conjunct, EntryTriggering.EntryTriggering)
untriggering (relation, effect) = case effect of
  PlayerEffect.EntriesTrigger e | Maybe.isNothing (EntriesTrigger.tapping e) -> Just (relation, (EntriesTrigger.entrants e, EntriesTrigger.move e), EntriesTrigger.bearers e, EntriesTrigger.triggering e)
  _ -> Nothing

-- | "A creature you control attacking", "you gaining life".
happening :: Grammar [Happening]
happening =
  let nothing = Filter.And []
      one = Grammar.partial (Just . pure) (\event -> case event of [h] -> Just h; _ -> Nothing)
      of_ move = Grammar.partial (\f -> Just (f, move)) (\(f, m) -> Monad.guard (m == move) *> Just f)
   in Grammar.choice
        [ befalling (Syntax.Cost.articled Noun.Permanent),
          one (Grammar.exactly "you gaining life" (nothing, TriggeringMove.GainingLife)),
          one (Grammar.exactly "a player drawing a card" (nothing, TriggeringMove.Drawing)),
          -- CR 708.8.
          one (Grammar.exactly "turning a face-down permanent face up" (standing nothing, TriggeringMove.TurningFaceUp)),
          one (of_ TriggeringMove.CastingOrCopying (Grammar.before "you casting or copying " (Syntax.Cost.articled Noun.Spell)))
        ]

-- | What befalls the permanents described, one thing or two.
befalling :: Grammar Noun.Conjunct -> Grammar [Happening]
befalling who =
  let moves =
        [ (" entering", [TriggeringMove.Entering]),
          (" entering the battlefield", [TriggeringMove.Entering]),
          (" dying", [TriggeringMove.Dying]),
          (" attacking", [TriggeringMove.Attacking]),
          (" dealing combat damage to a player", [TriggeringMove.DealingCombatDamageToPlayer]),
          (" being dealt damage", [TriggeringMove.BeingDealtDamage]),
          (" becoming the target of a spell or ability", [TriggeringMove.BecomingTarget]),
          (" entering or dying", [TriggeringMove.Entering, TriggeringMove.Dying]),
          (" entering or leaving the battlefield", [TriggeringMove.Entering, TriggeringMove.Leaving])
        ]
      -- "A permanent" says nothing of it but where it is (CR 109.2).
      -- A creature card or spell may be a target too.
      placed f each = if Foldable.null (Noun.conjuncts f) || Foldable.elem TriggeringMove.BecomingTarget each then standing f else f
      make (f, each) = fmap ((,) (placed f each)) each
      match event = do
        f <- fmap fst (Maybe.listToMaybe event)
        Monad.guard (Foldable.all ((== f) . fst) event) *> Just (anywhere f, fmap snd event)
   in Grammar.partial (Just . make) match (Grammar.both who (Grammar.spelled (fmap (Bifunctor.first Text.pack) moves)))

yours :: Noun.Conjunct
yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)

-- | A permanent described, which is on the battlefield (CR 109.2).
standing :: Noun.Conjunct -> Noun.Conjunct
standing f = Noun.conjunction (Filter.IsInZone Zone.Battlefield : Noun.conjuncts f)

-- | 'standing' undone.
anywhere :: Noun.Conjunct -> Noun.Conjunct
anywhere = Noun.conjunction . filter (/= Filter.IsInZone Zone.Battlefield) . Noun.conjuncts

-- | A description with one conjunct more, and with it taken away, both of the
-- second alone where the description is of either of two.
with :: Noun.Conjunct -> Noun.Conjunct -> Noun.Conjunct
with g f = case f of
  Filter.Or [a, b] -> Filter.Or [a, with g b]
  _ -> Noun.conjunction (Noun.conjuncts f <> [g])

without :: Noun.Conjunct -> Noun.Conjunct -> Maybe Noun.Conjunct
without g f = case f of
  Filter.Or [a, b] -> fmap (\c -> Filter.Or [a, c]) (without g b)
  _ -> Monad.guard (Foldable.elem g (Noun.conjuncts f)) *> Just (Noun.conjunction (List.delete g (Noun.conjuncts f)))
