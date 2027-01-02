{-# LANGUAGE Safe #-}

-- Replacement effects (CR 614.1): "If you would gain life, you gain twice that
-- much life instead", as a static ability or lasting for a turn.
module Parun.Oracle.Syntax.Replacement where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Damage as Damage
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Prevention as Prevention
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Syntax.Token as Token
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Oracle.Syntax.Turn as Turn
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CeilingSpan as CeilingSpan
import qualified Parun.Types.ComparedTo as ComparedTo
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterPattern as CounterPattern
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.CounterSubject as CounterSubject
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.DieRollRewrite as DieRollRewrite
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.IgnoredRoll as IgnoredRoll
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeGainCause as LifeGainCause
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeLossPattern as LifeLossPattern
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PayToEnterBy as PayToEnterBy
import qualified Parun.Types.PhasePattern as PhasePattern
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TokenKinds as TokenKinds
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

type Grammar = Reference.Grammar

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Replacement = ReplacementEffect.ReplacementEffect Card.Card Ability Effect

-- | What is done in place of an event or beside it, given how an instruction is
-- read and how what a prevention adds to it is.
data Saying = MkSaying
  { instruction :: Grammar [Effect],
    rider :: Grammar (RiderObligation.RiderObligation, [Effect])
  }

-- | No instructions at all, where only the engine's own rewrites are read.
silent :: Saying
silent = MkSaying {instruction = Grammar.choice [], rider = Grammar.choice []}

-- | An event with the condition or the time it must come at, after its words.
type Timed = Grammar (Maybe Condition.Type.Condition)

-- | A static ability's replacement effects, of which one sentence may state two.
replacing :: Saying -> Grammar [PrintedReplacement.PrintedReplacement Card.Card Ability Effect]
replacing saying =
  let -- "While you have no cards in hand", closing the event.
      timed = Grammar.choice [Grammar.exactly "" Nothing, Damage.some (Grammar.before " while " (Grammar.admitting (const (/= countered)) Condition.condition))]
      -- What Damage.covered reads as the permanent's own: "~ while it has a +1/+1
      -- counter on it".
      countered = Comparing.compares (Quantity.ObjectCounters CounterKind.PlusOnePlusOne) Comparison.AtLeast 1
      made = printed Set.empty
      apart p = (PrintedReplacement.condition p, PrintedReplacement.effect p)
      -- It says so wherever it is (CR 113.6).
      anywhere = Grammar.embed (printed (Set.fromList [Zone.Library, Zone.Hand, Zone.Graveyard, Zone.Battlefield, Zone.Stack, Zone.Exile, Zone.Command])) (Just . apart) (redirected (Grammar.exactly (Reference.self <> " would be put into a graveyard from anywhere") (Filter.IsSource, PlayerRelation.AnyPlayer)) timed)
      bare = Grammar.choice [Grammar.partial (Just . (,) Nothing) (\(gate, r) -> maybe (Just r) (const Nothing) gate) constant, replaced saying timed]
      gated =
        Grammar.choice
          [ bare,
            Grammar.partial
              (\(gate, (inner, r)) -> Monad.guard (Maybe.isNothing inner) *> Just (Just gate, r))
              (\(gate, r) -> fmap (\c -> (c, (Nothing, r))) gate)
              (Grammar.both opening bare)
          ]
      -- "During your turn, ", "as long as you control a creature, ".
      opening = Grammar.choice [Grammar.partial (\gate -> case gate of Static.While c -> Just c; _ -> Nothing) (Just . Static.While) Static.opening, Grammar.before "if " (Grammar.after Condition.condition ", ")]
   in Grammar.choice [Grammar.only (Grammar.embed made (Just . apart) gated), Grammar.only anywhere, Grammar.embed (fmap (made . (,) Nothing)) (Just . fmap PrintedReplacement.effect) mutual]

printed :: Set.Set Zone.Zone -> (Maybe Condition.Type.Condition, Replacement) -> PrintedReplacement.PrintedReplacement Card.Card Ability Effect
printed zones (gate, r) = PrintedReplacement.MkPrintedReplacement {PrintedReplacement.condition = gate, PrintedReplacement.effect = r, PrintedReplacement.functionsFrom = zones, PrintedReplacement.name = Nothing}

-- | What prevents or redirects damage for as long as the ability functions:
-- "Prevent all damage that would be dealt to ~ by creatures" (CR 615.1).
constant :: Grammar Replacement
constant =
  let both_ = Grammar.both
      -- Whom it is dealt to, who deals it, or both.
      to = Grammar.before " to " whom
      by = Grammar.before " by " (Damage.dealers Oracle.Filter.Plural)
      whom = Grammar.choice [Damage.covered Oracle.Filter.Plural, Grammar.partial (\f -> Just (Nothing, Just f)) (\(p, f) -> maybe f (const Nothing) p) (Grammar.choice [Damage.itself, Damage.host])]
      from = Grammar.choice [Damage.dealers Oracle.Filter.Plural, Damage.itself, Damage.host]
      ends =
        Grammar.choice
          [ Grammar.partial (\c -> Just (c, Filter.And [])) (\(c, f) -> Monad.guard (f == Filter.And []) *> Just c) to,
            Grammar.partial (\f -> Just (nobody, f)) (\(c, f) -> Monad.guard (c == nobody) *> Just f) (Grammar.before " by " from),
            Grammar.partial Just (\(c, f) -> Monad.guard (c /= nobody && f /= Filter.And []) *> Just (c, f)) (both_ to by)
          ]
      nobody = (Nothing, Nothing)
      passively = both_ (Grammar.after Damage.kinded " that would be dealt") ends
      actively =
        Grammar.partial
          (\(k, (f, c)) -> Just (k, (Maybe.fromMaybe nobody c, f)))
          (\(k, (c, f)) -> Just (k, (f, Monad.guard (c /= nobody) *> Just c)))
          (both_ (Grammar.after Damage.kinded " that ") (both_ (Grammar.after from " would deal") (Damage.maybe_ to)))
      -- What the source is attached to as the damage would be dealt.
      hosted :: Grammar Noun.Conjunct
      hosted = Grammar.embed (const Filter.IsHostOfSource) (const (Just (ObjectRef.EachMatching Filter.IsHostOfSource))) Reference.host
      preventing (k, (c, f)) = harming (Prevention.matching k f c) DamageRewrite.PreventAll
      prevented r = case r of
        ReplacementEffect.DamageR d -> fmap (\c -> (DamagePattern.whichKind (DamageR.matching d), (c, DamagePattern.whatSource (DamageR.matching d)))) (coveredBy (DamageR.matching d))
        _ -> Nothing
      taking ((k, (c, f)), onto) = harming (Prevention.matching k f c) (DamageRewrite.RedirectMatching onto)
      taken r = case r of
        ReplacementEffect.DamageR d | DamageRewrite.RedirectMatching onto <- DamageR.rewrite d -> fmap (\x -> (x, onto)) (prevented r)
        _ -> Nothing
   in Grammar.choice
        [ Grammar.embed preventing prevented (Grammar.before "prevent all " (Grammar.choice [passively, actively])),
          Grammar.embed taking taken (Grammar.before "all " (Grammar.both passively (Grammar.before " is dealt to " (Grammar.after (Grammar.choice [Grammar.exactly Reference.self Filter.IsSource, hosted]) " instead")))),
          -- CR 120.4c.
          floored,
          -- CR 614.10.
          Turn.skipped
        ]

-- | "Damage that would reduce your life total to less than 1 reduces it to 1
-- instead" (CR 120.4c).
floored :: Grammar Replacement
floored =
  let make n = ReplacementEffect.LifeLossR LifeLossR.MkLifeLossR {LifeLossR.matching = LifeLossPattern.MkLifeLossPattern {LifeLossPattern.whose = ControllerRelation.Related PlayerRelation.You, LifeLossPattern.whichCause = Just LifeLossCause.ByDamage}, LifeLossR.rewrite = LifeLossRewrite.LeaveAtLeast (Integer.toNaturalSaturating n)}
   in Grammar.partial
        (\(a, b) -> Monad.guard (a == b) *> Just (make a))
        (\r -> case r of ReplacementEffect.LifeLossR l | LifeLossRewrite.LeaveAtLeast n <- LifeLossR.rewrite l, r == make (toInteger n) -> Just (toInteger n, toInteger n); _ -> Nothing)
        (Grammar.both (Grammar.before "damage that would reduce your life total to less than " Grammar.digits) (Grammar.before " reduces it to " (Grammar.after Grammar.digits " instead")))

-- | "Prevent all combat damage that would be dealt to and dealt by enchanted
-- creature", an effect for each.
mutual :: Grammar [Replacement]
mutual =
  let pair (k, f) = [harming (Prevention.matching k (Filter.And []) (Nothing, Just f)) DamageRewrite.PreventAll, harming (Prevention.matching k f (Nothing, Nothing)) DamageRewrite.PreventAll]
      who = Grammar.choice [Damage.itself, Damage.host, Damage.objects Noun.Permanent Oracle.Filter.Plural]
      match rs = case rs of
        [_, ReplacementEffect.DamageR d] -> Just (DamagePattern.whichKind (DamageR.matching d), DamagePattern.whatSource (DamageR.matching d))
        _ -> Nothing
   in Grammar.embed pair match (Grammar.before "prevent all " (Grammar.both (Grammar.after Damage.kinded " that would be dealt to and dealt by ") who))

harming :: DamagePattern.DamagePattern -> DamageRewrite.DamageRewrite Effect -> Replacement
harming matching rewrite = ReplacementEffect.DamageR DamageR.MkDamageR {DamageR.matching = matching, DamageR.rewrite = rewrite, DamageR.riders = Seq.empty, DamageR.optional = False, DamageR.eachSource = False}

coveredBy :: DamagePattern.DamagePattern -> Maybe Damage.Covered
coveredBy p = fmap (\who -> (who, DamagePattern.whatRecipient p)) (Damage.unrelated (DamagePattern.whoRecipient p))

-- | "If [an event would happen], [another does] instead" (CR 614.1a), given what
-- closes the event.
replaced :: Saying -> Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
replaced saying timed = Grammar.choice (fmap (\g -> g timed) [damaging saying, dying, reanimating, gaining, losing, drawing saying, making, counting, multiplying, rolling, spared, paying, elapsing saying])

-- | An event's words, its time, and what is done instead.
occurring :: Timed -> Grammar a -> Grammar b -> Grammar (Maybe Condition.Type.Condition, (a, b))
occurring timed event rewrite =
  Grammar.partial
    (\((a, gate), b) -> Just (gate, (a, b)))
    (\(gate, (a, b)) -> Just ((a, gate), b))
    (Grammar.both (Grammar.before "if " (Grammar.both event timed)) (Grammar.before ", " rewrite))

-- | The event's effect of the parts, the condition kept.
building :: (a -> Replacement) -> (Replacement -> Maybe a) -> Grammar (Maybe Condition.Type.Condition, a) -> Grammar (Maybe Condition.Type.Condition, Replacement)
building make match = Grammar.embed (fmap make) (traverse match)

-- | "If a source would deal damage to you, prevent 1 of that damage" (CR 615.10).
damaging :: Saying -> Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
damaging saying timed =
  let nobody = (Nothing, Nothing)
      amount = Grammar.choice [Grammar.exactly "" Nothing, Damage.some (Grammar.after Grammar.digits " or more "), Grammar.partial (Just . Just . negate) (Monad.mfilter (>= 0) . fmap negate) (Grammar.after Grammar.digits " or less ")]
      quantified n = case n of
        Nothing -> Nothing
        Just k
          | k > 0 -> Just ComparedTo.MkComparedTo {ComparedTo.comparison = Comparison.AtLeast, ComparedTo.threshold = Quantity.Literal k}
          | otherwise -> Just ComparedTo.MkComparedTo {ComparedTo.comparison = Comparison.AtMost, ComparedTo.threshold = Quantity.Literal (negate k)}
      unquantified c = case c of
        Nothing -> Just Nothing
        Just (ComparedTo.MkComparedTo Comparison.AtLeast (Quantity.Literal k)) -> Just (Just k)
        Just (ComparedTo.MkComparedTo Comparison.AtMost (Quantity.Literal k)) -> Just (Just (negate k))
        _ -> Nothing
      -- "A source would deal 3 or more damage to you", whose words are of each.
      active =
        Grammar.partial
          (\(f, ((n, k), c)) -> Just (True, (Prevention.matching k f (Maybe.fromMaybe nobody c)) {DamagePattern.whatAmount = quantified n}))
          (\(each, p) -> do Monad.guard each; c <- coveredBy p; n <- unquantified (DamagePattern.whatAmount p); Just (DamagePattern.whatSource p, ((n, DamagePattern.whichKind p), Monad.guard (c /= nobody) *> Just c)))
          (Grammar.both (Grammar.after (Damage.dealers Oracle.Filter.Singular) " would deal ") (Grammar.both (Grammar.both amount Damage.kinded) recipient))
      recipient = Grammar.choice [Grammar.exactly " to a permanent or player" Nothing, Damage.maybe_ (Grammar.before " to " (Grammar.choice [Damage.covered Oracle.Filter.Singular, Damage.covered Oracle.Filter.Plural]))]
      passive =
        Grammar.partial
          (\(k, c) -> Just (False, Prevention.matching k (Filter.And []) c))
          (\(each, p) -> do Monad.guard (not each && DamagePattern.whatSource p == Filter.And []); c <- coveredBy p; Just (DamagePattern.whichKind p, c))
          (Grammar.both (Grammar.after Damage.kinded " would be dealt to ") (Damage.covered Oracle.Filter.Singular))
      -- A row prevents or replaces all the damage dealt at once as one event, or
      -- each source's (CR 700.1).
      whole rewrite = case rewrite of
        DamageRewrite.PreventAll -> True
        DamageRewrite.RunEffects _ _ -> True
        _ -> False
      make ((each, p), (rewrite, rs)) = ReplacementEffect.DamageR DamageR.MkDamageR {DamageR.matching = p, DamageR.rewrite = rewrite, DamageR.riders = Seq.fromList rs, DamageR.optional = False, DamageR.eachSource = each && whole rewrite}
      match r = case r of
        ReplacementEffect.DamageR d -> foldMap (\each -> [((each, DamageR.matching d), (DamageR.rewrite d, Foldable.toList (DamageR.riders d)))]) (if whole (DamageR.rewrite d) then [DamageR.eachSource d] else [True, False])
        _ -> []
      parts = occurring timed (Grammar.choice [active, passive]) (rewriting saying)
   in parts
        { Grammar.parse = Grammar.parse (Grammar.partial (Just . fmap make) (const Nothing) parts),
          Grammar.render = \s (gate, r) -> Foldable.concatMap (\x -> Monad.guard (make x == r) *> Grammar.render parts s (gate, x)) (match r)
        }

-- | What becomes of the damage, and what else happens as it is prevented.
rewriting :: Saying -> Grammar (DamageRewrite.DamageRewrite Effect, [Effect])
rewriting saying =
  let bare = Grammar.partial (\r -> Just (r, [])) (\(r, es) -> Monad.guard (Foldable.null es) *> Just r)
      scaled :: Grammar Scaling.Scaling -> Grammar (DamageRewrite.DamageRewrite Effect)
      scaled = Grammar.embed DamageRewrite.Scale (\r -> case r of DamageRewrite.Scale x -> Just x; _ -> Nothing)
      -- Whom it is dealt to, said again.
      again = Grammar.choice (Grammar.word "" : fmap (Scope.rarely . Grammar.word) [" to that permanent or player", " to that player or permanent", " to that player", " to that creature", " to that permanent", " to you", " to it", " to " <> Reference.self, " to equipped creature"])
      who = Grammar.choice [Grammar.word "it deals ", Scope.rarely (Grammar.word "that source deals ")]
      silently = Grammar.partial (\(((), a), ()) -> Just a) (\a -> Just (((), a), ()))
      deals g = Grammar.choice [Grammar.after (silently (Grammar.both (Grammar.both who g) again)) " instead", Scope.rarely (Grammar.before "instead " (silently (Grammar.both (Grammar.both who g) again)))]
      times =
        Grammar.choice
          ( fmap (\(n, word) -> Grammar.exactly (word <> " that damage") (Scaling.Multiply n)) [(2, "double"), (3, "triple")]
              <> [Scope.rarely (Grammar.exactly "twice that much damage" (Scaling.Multiply 2)), Grammar.exactly "half that damage, rounded down," Scaling.Halve]
          )
      -- CR 615.1a.
      upTo = Grammar.partial (\n -> Just (DamageRewrite.PreventUpTo CeilingSpan.EachRecipient Nothing n, [])) (\(r, es) -> case r of DamageRewrite.PreventUpTo CeilingSpan.EachRecipient Nothing n | Foldable.null es -> Just n; _ -> Nothing) (Grammar.before "prevent " (Grammar.after Number.amount " of that damage"))
      defined :: Grammar (DamageRewrite.DamageRewrite Effect, [Effect])
      defined = Count.defining (const id) (const Nothing) upTo
      riding :: Grammar (RiderObligation.RiderObligation, [Effect]) -> Grammar (DamageRewrite.DamageRewrite Effect, [Effect])
      riding = Grammar.partial (\(obligation, es) -> Monad.guard (obligation == RiderObligation.Mandatory) *> Just (DamageRewrite.PreventAll, es)) (\(r, es) -> Monad.guard (r == DamageRewrite.PreventAll && not (Foldable.null es)) *> Just (RiderObligation.Mandatory, es))
      -- "Prevent that damage and put that many +1/+1 counters on it", of all it
      -- would have been.
      offered = SlotName.MkSlotName (Text.pack "thatDamage")
      instead :: Grammar [Effect] -> Grammar (DamageRewrite.DamageRewrite Effect, [Effect])
      instead = Grammar.partial (\es -> Just (DamageRewrite.RunEffects (Seq.fromList es) Seq.empty, [])) (\(r, rs) -> case r of DamageRewrite.RunEffects es rest | Foldable.null rest, Foldable.null rs -> Just (Foldable.toList es); _ -> Nothing)
   in Grammar.choice
        [ bare (scaled (deals times)),
          bare (scaled (Grammar.embed (Scaling.AddMore . Quantity.Literal) (\x -> case x of Scaling.AddMore (Quantity.Literal n) -> Just n; _ -> Nothing) (deals (Grammar.before "that much damage plus " Grammar.digits)))),
          bare (scaled (Grammar.embed (Scaling.Subtract . Integer.toNaturalSaturating) (\x -> case x of Scaling.Subtract n -> Just (toInteger n); _ -> Nothing) (deals (Grammar.before "that much damage minus " Grammar.digits)))),
          bare (scaled (Grammar.embed (Scaling.Exactly . Quantity.Literal) (\x -> case x of Scaling.Exactly (Quantity.Literal n) -> Just n; _ -> Nothing) (deals (Grammar.after Grammar.digits " damage")))),
          defined,
          bare (Grammar.embed (DamageRewrite.PreventAllBut . Integer.toNaturalSaturating) (\r -> case r of DamageRewrite.PreventAllBut n -> Just (toInteger n); _ -> Nothing) (Grammar.before "prevent all but " (Grammar.after Grammar.digits " of that damage"))),
          bare (Grammar.exactly "prevent that damage" DamageRewrite.PreventAll),
          bare (Grammar.exactly "prevent half that damage, rounded up" (DamageRewrite.PreventHalf Rounding.Up)),
          riding (Grammar.before "prevent that damage" (Grammar.choice [rider saying, obliged (Grammar.before " and " (amounting offered (instruction saying))), obliged (Grammar.before ". " (amounting offered (instruction saying)))])),
          instead (Grammar.after (amounting Target.thatMuchSlot (instruction saying)) " instead"),
          Scope.rarely (instead (Grammar.before "instead " (amounting Target.thatMuchSlot (instruction saying))))
        ]

-- | What is done whether anyone likes it or not.
obliged :: Grammar a -> Grammar (RiderObligation.RiderObligation, a)
obliged = Grammar.partial (Just . (,) RiderObligation.Mandatory) (\(obligation, a) -> Monad.guard (obligation == RiderObligation.Mandatory) *> Just a)

-- | Words in which "that much" and "that many" are the slot's amount.
amounting :: SlotName.SlotName -> Grammar a -> Grammar a
amounting slot g =
  let entered s = s {Scope.much = Just (Quantity.InSlot slot)}
      left s after = after {Scope.much = Scope.much s}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, left s after, rest)) (Grammar.parse g (entered s) t),
          Grammar.render = \s a -> fmap (fmap (left s)) (Grammar.render g (entered s) a)
        }

-- | "If a creature you control would die, exile it instead" (CR 700.4), or
-- whatever else is put into a graveyard.
dying :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
dying timed =
  let creature = Grammar.admitting (const Trigger.aboutCreatures) (Damage.standing (Damage.objects Noun.Permanent Oracle.Filter.Singular))
      itself :: Grammar Noun.Conjunct
      itself = Grammar.exactly Reference.self Filter.IsSource
      battlefield = Filter.IsInZone Zone.Battlefield
      -- What this resolution named: "that creature", "a creature dealt damage
      -- this way".
      bound :: [Noun.Conjunct] -> Grammar SlotName.SlotName -> Grammar Noun.Conjunct
      bound fs = Grammar.partial (\slot -> Just (Filter.And (Filter.IsBound slot : fs))) (\f -> case f of Filter.And (Filter.IsBound slot : gs) | gs == fs -> Just slot; _ -> Nothing)
      creatureCard = Filter.HasCardType CardType.Creature
      -- CR 120.1: by the source, this turn.
      harmed = Filter.And [creatureCard, battlefield, Filter.DealtDamageThisTurn Nothing (Just Filter.IsSource) False 1 Lookback.ThisTurn]
      dies = Grammar.choice [Grammar.after (Grammar.choice [creature, Grammar.exactly ("a creature dealt damage by " <> Reference.self <> " this turn") harmed, itself, bound [battlefield] (Grammar.admitting (const (/= Target.selfSlot)) (Grammar.choice [Reference.that, Reference.thatTitled, Reference.pronoun "it"])), Grammar.exactly "a creature dealt damage this way" (Filter.And [Filter.IsBound damagedSlot, creatureCard, battlefield]), Grammar.exactly "a permanent dealt damage this way" (Filter.And [Filter.IsBound damagedSlot, battlefield])]) " would die"]
      yard = Grammar.choice [Grammar.exactly "a" PlayerRelation.AnyPlayer, Grammar.exactly "your" PlayerRelation.You, Grammar.exactly "an opponent's" PlayerRelation.Opponent]
      cards :: Grammar Noun.Conjunct
      cards = Grammar.choice [Grammar.exactly "a card you didn't control" (Filter.And [Filter.IsCard, Filter.Not (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))]), Grammar.exactly "a card or token" (Filter.Or [Filter.IsCard, Filter.IsToken]), Grammar.exactly "a card" Filter.IsCard, Grammar.partial (\f -> Monad.guard (f /= Filter.And []) *> Just (Filter.And (Filter.IsCard : Noun.conjuncts f))) (\f -> case f of Filter.And (Filter.IsCard : fs) -> Just (Noun.conjunction fs); _ -> Nothing) (Cost.articled Noun.Card)]
      moved = Grammar.choice [Grammar.partial (\f -> Just (f, PlayerRelation.AnyPlayer)) (\(f, who) -> Monad.guard (who == PlayerRelation.AnyPlayer) *> Just f) dies, Grammar.both (Grammar.after cards " would be put into ") (Grammar.after yard " graveyard from anywhere")]
   in redirected moved timed

-- | What would be put into a graveyard, and whose, and where it goes instead.
redirected :: Grammar (Noun.Conjunct, PlayerRelation.PlayerRelation) -> Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
redirected moved timed =
  let -- Where it goes, whether it is revealed and shuffled in, and which end of a
      -- library.
      place zone = (zone, (False, False, LibraryPosition.defaultValue))
      it literal = fmap literal ["it", "that card", "that creature"]
      goes =
        [Grammar.exactly "exile it instead" (place Zone.Exile), Grammar.exactly "return it to its owner's hand instead" (place Zone.Hand)]
          <> fmap (\t -> Scope.rarely (Grammar.exactly t (place Zone.Exile))) (drop 1 (it (\noun -> "exile " <> noun <> " instead")) <> it ("instead exile " <>))
          <> [ Grammar.exactly "put it on top of its owner's library instead" (Zone.Library, (False, False, LibraryPosition.Top)),
               Grammar.exactly "put it on the bottom of its owner's library instead" (Zone.Library, (False, False, LibraryPosition.Bottom)),
               Grammar.exactly "shuffle it into its owner's library instead" (Zone.Library, (False, True, LibraryPosition.defaultValue)),
               Grammar.exactly ("reveal " <> Reference.self <> " and shuffle it into its owner's library instead") (Zone.Library, (True, True, LibraryPosition.defaultValue))
             ]
      -- "Exile that card with an ice counter on it instead" (CR 122.6).
      plain = Grammar.partial (Just . (,) Nothing) (\(held, x) -> Monad.guard (Maybe.isNothing held) *> Just x)
      laden =
        Grammar.partial
          (\(n, kind) -> Just (Just (WithCounters.MkWithCounters (Map.singleton kind n)), place Zone.Exile))
          (\(held, x) -> Monad.guard (x == place Zone.Exile) *> (held >>= \(WithCounters.MkWithCounters ks) -> case Map.toList ks of [(kind, n)] -> Just (n, kind); _ -> Nothing))
          (Grammar.before "exile that card with " (Grammar.after Cost.tallied " on it instead"))
      make ((f, who), (held, (zone, (revealing, shuffling, position)))) =
        ReplacementEffect.ZoneChangeR
          ZoneChangeR.MkZoneChangeR
            { ZoneChangeR.matching = ZoneChangePattern.MkZoneChangePattern {ZoneChangePattern.whenDestination = Just Zone.Graveyard, ZoneChangePattern.whoseObject = ControllerRelation.Related who, ZoneChangePattern.whatObject = f, ZoneChangePattern.whenDiscarded = Nothing, ZoneChangePattern.causedBy = Nothing, ZoneChangePattern.duringResolution = False},
              ZoneChangeR.destination = zone,
              ZoneChangeR.revealing = revealing,
              ZoneChangeR.shuffling = shuffling,
              ZoneChangeR.position = position,
              ZoneChangeR.optional = False,
              ZoneChangeR.counters = held,
              ZoneChangeR.riders = Seq.empty
            }
      match r = case r of
        ReplacementEffect.ZoneChangeR z | ControllerRelation.Related who <- ZoneChangePattern.whoseObject (ZoneChangeR.matching z) -> Just ((ZoneChangePattern.whatObject (ZoneChangeR.matching z), who), (ZoneChangeR.counters z, (ZoneChangeR.destination z, (ZoneChangeR.revealing z, ZoneChangeR.shuffling z, ZoneChangeR.position z))))
        _ -> Nothing
   in building make match (occurring timed moved (Grammar.choice (laden : fmap plain goes)))

-- | "If a nontoken creature would enter and it wasn't cast, exile it instead" (CR
-- 614.1a).
reanimating :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
reanimating timed =
  let uncast = Filter.Not (Filter.WasCastFrom Nothing)
      make f = let z = exiling (Noun.conjunction (Noun.conjuncts f <> [uncast])) in ReplacementEffect.ZoneChangeR z {ZoneChangeR.matching = (ZoneChangeR.matching z) {ZoneChangePattern.whenDestination = Just Zone.Battlefield}}
      match r = case r of
        ReplacementEffect.ZoneChangeR z | let fs = Noun.conjuncts (ZoneChangePattern.whatObject (ZoneChangeR.matching z)), Foldable.elem uncast fs -> Just (Noun.conjunction (List.delete uncast fs), ())
        _ -> Nothing
   in Grammar.mentioning " would enter and it wasn't cast" . building (make . fst) match $
        occurring timed (Reference.forgetting (Grammar.after (Cost.articled Noun.Permanent) " would enter and it wasn't cast")) (Grammar.word "exile it instead")

-- | What would leave the battlefield is exiled wherever it would go (CR 614.1a).
confining :: Noun.Conjunct -> Replacement
confining = ReplacementEffect.ZoneChangeR . exiling

-- | What matches is exiled wherever it would go.
exiling :: Noun.Conjunct -> ZoneChangeR.ZoneChangeR Effect
exiling f =
  ZoneChangeR.MkZoneChangeR
    { ZoneChangeR.matching = ZoneChangePattern.MkZoneChangePattern {ZoneChangePattern.whenDestination = Nothing, ZoneChangePattern.whoseObject = ControllerRelation.Related PlayerRelation.AnyPlayer, ZoneChangePattern.whatObject = f, ZoneChangePattern.whenDiscarded = Nothing, ZoneChangePattern.causedBy = Nothing, ZoneChangePattern.duringResolution = False},
      ZoneChangeR.destination = Zone.Exile,
      ZoneChangeR.revealing = False,
      ZoneChangeR.shuffling = False,
      ZoneChangeR.position = LibraryPosition.defaultValue,
      ZoneChangeR.optional = False,
      ZoneChangeR.counters = Nothing,
      ZoneChangeR.riders = Seq.empty
    }

elsewhere :: String
elsewhere = " would leave the battlefield, exile it instead of putting it anywhere else"

-- | "If ~ would leave the battlefield, exile it instead of putting it anywhere
-- else", as an ability something gains.
confined :: Grammar Static.Replacement
confined = Grammar.exactly ("if " <> Reference.self <> elsewhere) (printed Set.empty (Nothing, confining Filter.IsSource))

-- | The same of what an instruction put onto the battlefield.
confines :: Grammar Effect
confines =
  let make slot = Effect.Replace Replace.MkReplace {Replace.duration = Duration.Indefinite, Replace.uses = Uses.Unlimited, Replace.origin = ReplacementOrigin.Other, Replace.condition = Nothing, Replace.effect = confining (Filter.And [Filter.IsBound slot, Filter.IsInZone Zone.Battlefield])}
      match e = case e of
        Effect.Replace r | ReplacementEffect.ZoneChangeR z <- Replace.effect r, Filter.And (Filter.IsBound slot : _) <- ZoneChangePattern.whatObject (ZoneChangeR.matching z) -> Just slot
        _ -> Nothing
      it = Grammar.admitting (\s slot -> Scope.arrived s == Just slot) (Grammar.choice [Reference.pronoun "it", Reference.that, Scope.rarely (Reference.pronoun "the creature")])
   in Grammar.mentioning elsewhere (Grammar.embed make match (Grammar.before "if " (Grammar.after it elsewhere)))

-- | What an instruction dealt damage to, which "dealt damage this way" names.
damagedSlot :: SlotName.SlotName
damagedSlot = SlotName.MkSlotName (Text.pack "damaged")

-- | "If you would gain life, you gain twice that much life instead" (CR 119.10).
gaining :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
gaining timed =
  let make (who, rewrite) = ReplacementEffect.LifeGainR LifeGainR.MkLifeGainR {LifeGainR.whose = ControllerRelation.Related who, LifeGainR.whichCause = LifeGainCause.AnyCause, LifeGainR.rewrite = rewrite}
      match r = case r of
        ReplacementEffect.LifeGainR g | ControllerRelation.Related who <- LifeGainR.whose g -> Just (who, LifeGainR.rewrite g)
        _ -> Nothing
      scaled = Grammar.embed LifeGainRewrite.Scaled (\r -> case r of LifeGainRewrite.Scaled x -> Just x; _ -> Nothing)
      rewrites =
        [ scaled (Grammar.exactly "you gain twice that much life instead" (Scaling.Multiply 2)),
          scaled (Grammar.exactly "that player gains no life instead" (Scaling.Multiply 0)),
          scaled (Grammar.embed (Scaling.AddMore . Quantity.Literal) (\x -> case x of Scaling.AddMore (Quantity.Literal n) -> Just n; _ -> Nothing) (Grammar.before "you gain that much life plus " (Grammar.after Grammar.digits " instead"))),
          Grammar.exactly "that player loses that much life instead" LifeGainRewrite.LoseInstead,
          Grammar.exactly "draw that many cards instead" LifeGainRewrite.DrawInstead
        ]
   in building make match (occurring timed (Grammar.after somebody " would gain life") (Grammar.choice rewrites))

somebody :: Grammar PlayerRelation.PlayerRelation
somebody = Grammar.choice [Grammar.exactly "you" PlayerRelation.You, Grammar.exactly "an opponent" PlayerRelation.Opponent, Grammar.exactly "a player" PlayerRelation.AnyPlayer]

-- | "If an opponent would lose life, they lose twice that much life instead" (CR
-- 119.3).
losing :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
losing timed =
  let make who = ReplacementEffect.LifeLossR LifeLossR.MkLifeLossR {LifeLossR.matching = LifeLossPattern.MkLifeLossPattern {LifeLossPattern.whose = ControllerRelation.Related who, LifeLossPattern.whichCause = Nothing}, LifeLossR.rewrite = LifeLossRewrite.Scaled (Scaling.Multiply 2)}
      match r = case r of
        ReplacementEffect.LifeLossR l | ControllerRelation.Related who <- LifeLossPattern.whose (LifeLossR.matching l) -> Just (who, ())
        _ -> Nothing
   in building (make . fst) match (occurring timed (Grammar.after somebody " would lose life") (Grammar.choice [Grammar.word "they lose twice that much life instead", Scope.rarely (Grammar.word "that player loses twice that much life instead")]))

-- | "If you would draw a card, draw two cards instead" (CR 121.6).
drawing :: Saying -> Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
drawing saying timed =
  let make ((who, except), rewrite) = ReplacementEffect.DrawR DrawR.MkDrawR {DrawR.whose = ControllerRelation.Related who, DrawR.exceptFirstInDrawStep = except, DrawR.firstEachTurn = False, DrawR.exceptFirstEachTurn = False, DrawR.sourceKeyword = Nothing, DrawR.sourceFilter = Nothing, DrawR.rewrite = rewrite}
      match r = case r of
        ReplacementEffect.DrawR d | ControllerRelation.Related who <- DrawR.whose d -> Just ((who, DrawR.exceptFirstInDrawStep d), DrawR.rewrite d)
        _ -> Nothing
      excepting = Grammar.choice [Grammar.exactly "" False, Grammar.exactly " except the first one you draw in each of your draw steps" True, Grammar.exactly " except the first one they draw in each of their draw steps" True]
      drawn = Grammar.both (Grammar.after somebody " would draw a card") excepting
   in building make match (occurring timed drawn (undrawn saying))

-- | What a draw becomes.
undrawn :: Saying -> Grammar (DrawRewrite.DrawRewrite Effect)
undrawn saying =
  let -- The ones the engine names itself.
      make es = case es of
        [Effect.GainLife (PlayerQuantity.MkPlayerQuantity who (Quantity.Literal n))] | who == Reference.you, Just k <- Integer.toNatural n -> DrawRewrite.GainLife k
        [e@(Effect.Draw d)] | Quantity.Literal n <- Draw.quantity d, e == drawing_ n, Just k <- Integer.toNatural n -> DrawRewrite.DrawInstead k
        _ -> DrawRewrite.RunEffects False (Seq.fromList es)
      drawing_ n = Effect.Draw Draw.MkDraw {Draw.player = Reference.you, Draw.quantity = Quantity.Literal n, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing, Draw.fromBottom = False}
      match r = case r of
        DrawRewrite.GainLife n -> Just [Effect.GainLife (PlayerQuantity.MkPlayerQuantity Reference.you (Quantity.Literal (toInteger n)))]
        DrawRewrite.DrawInstead n -> Just [drawing_ (toInteger n)]
        DrawRewrite.RunEffects False es | not (Foldable.null es) -> Just (Foldable.toList es)
        _ -> Nothing
      run = Grammar.chunked (Grammar.choice [Grammar.word " and ", Grammar.word ", then "]) (instruction saying)
   in Grammar.choice
        [ Grammar.exactly "you may skip that draw instead" (DrawRewrite.RunEffects True Seq.empty),
          Grammar.exactly "skip that draw instead" (DrawRewrite.RunEffects False Seq.empty),
          Scope.rarely (Grammar.exactly "that player skips that draw instead" (DrawRewrite.RunEffects False Seq.empty)),
          Grammar.exactly "instead that player skips that draw and you draw a card" DrawRewrite.YouDraw,
          Grammar.embed make match (Grammar.after run " instead"),
          Grammar.embed make match (Grammar.before "instead " run)
        ]

-- | "If one or more tokens would be created under your control, twice that many
-- of those tokens are created instead" (CR 614.1a).
making :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
making timed =
  let anyone = ControllerRelation.Related PlayerRelation.AnyPlayer
      yours = ControllerRelation.Related PlayerRelation.You
      make ((creator, whose, f, byEffect), (scaling, plus)) = ReplacementEffect.TokenR TokenR.MkTokenR {TokenR.matching = TokenPattern.MkTokenPattern {TokenPattern.creator = creator, TokenPattern.whose = whose, TokenPattern.whatToken = f, TokenPattern.effectsOnly = byEffect, TokenPattern.firstEachTurn = False}, TokenR.scaling = scaling, TokenR.plus = plus, TokenR.underYourControl = False, TokenR.optional = False}
      match r = case r of
        ReplacementEffect.TokenR t -> let p = TokenR.matching t in Just ((TokenPattern.creator p, TokenPattern.whose p, TokenPattern.whatToken p, TokenPattern.effectsOnly p), (TokenR.scaling t, TokenR.plus t))
        _ -> Nothing
      -- "One or more artifact tokens".
      kinds = Grammar.before "one or more " (Grammar.partial (Just . Noun.conjunction . filter (/= Filter.IsToken)) (Just . (<> [Filter.IsToken]) . Noun.conjuncts) (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
      under = Grammar.choice [Grammar.exactly " under your control" yours, Grammar.exactly "" anyone]
      created = Grammar.partial (\(f, whose) -> Just (anyone, whose, f, False)) (\(creator, whose, f, byEffect) -> Monad.guard (creator == anyone && not byEffect) *> Just (f, whose)) (Grammar.both (Grammar.after kinds " would be created") under)
      effected = Grammar.partial (\(f, whose) -> Just (anyone, whose, f, True)) (\(creator, whose, f, byEffect) -> Monad.guard (creator == anyone && byEffect) *> Just (f, whose)) (Grammar.both (Grammar.before "an effect would create " kinds) under)
      own = Grammar.partial (\f -> Just (yours, anyone, f, False)) (\(creator, whose, f, byEffect) -> Monad.guard (creator == yours && whose == anyone && not byEffect) *> Just f) (Grammar.before "you would create " kinds)
      twice = (Just (Scaling.Multiply 2), Nothing)
      -- One more token, of a kind of its own.
      more :: Grammar Card.Card -> Grammar (Maybe Scaling.Scaling, Maybe (TokenPlus.TokenPlus Card.Card Effect))
      more = Grammar.embed (\c -> (Nothing, Just (TokenPlus.One c))) (\(_, plus) -> case plus of Just (TokenPlus.One c) -> Just c; _ -> Nothing)
      one = many (Token.token (Grammar.choice []) Oracle.Filter.Singular)
      many :: Grammar (TapState.TapState, Card.Card) -> Grammar Card.Card
      many = Grammar.partial (\(state, c) -> Monad.guard (state == TapState.Untapped) *> Just c) (Just . (,) TapState.Untapped)
      plurally = many (Token.token (Grammar.choice []) Oracle.Filter.Plural)
      thatMany make_ match_ = Grammar.embed (\c -> (Nothing, Just (make_ c))) (\(_, plus) -> plus >>= match_) plurally
      swapped, matched :: Grammar (Maybe Scaling.Scaling, Maybe (TokenPlus.TokenPlus Card.Card Effect))
      swapped = thatMany (TokenPlus.Instead . TokenKinds.OneOf . NonEmpty.singleton) (\plus -> case plus of TokenPlus.Instead (TokenKinds.OneOf cs) -> Damage.alone (Foldable.toList cs); _ -> Nothing)
      matched = thatMany TokenPlus.ThatMany (\plus -> case plus of TokenPlus.ThatMany c -> Just c; _ -> Nothing)
      article g = Grammar.choice (fmap (\literal -> Grammar.before literal g) ["a ", "an "] <> [Scope.rarely (Grammar.before "an additional " g)])
      joined event rewrite = occurring timed event (Grammar.choice rewrite)
   in building make match $
        Grammar.choice
          [ joined created [Grammar.exactly "twice that many of those tokens are created instead" twice, more (Grammar.before "those tokens plus " (Grammar.after (article one) " are created instead")), Grammar.before "those tokens plus that many " (Grammar.after matched " are created instead"), Grammar.before "that many " (Grammar.after swapped " are created instead")],
            joined effected [Grammar.exactly "it creates twice that many of those tokens instead" twice],
            joined own [Grammar.exactly "create twice that many of those tokens instead" twice, more (Grammar.before "instead create those tokens plus " (article one))]
          ]

-- | "If one or more +1/+1 counters would be put on a creature you control, that
-- many plus one +1/+1 counters are put on it instead" (CR 122.6).
counting :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
counting timed =
  let make ((subject, kind), (f, scaling)) =
        let (held, rest) = List.partition isHolder (Noun.conjuncts f)
            whose = Maybe.fromMaybe (ControllerRelation.Related PlayerRelation.AnyPlayer) (Maybe.listToMaybe (Maybe.mapMaybe holderOf held))
         in ReplacementEffect.CounterR CounterR.MkCounterR {CounterR.matching = CounterPattern.MkCounterPattern {CounterPattern.whichKind = kind, CounterPattern.subject = subject, CounterPattern.whose = whose, CounterPattern.onWhat = Noun.conjunction rest, CounterPattern.onWho = Nothing, CounterPattern.whichPlayerKind = Nothing}, CounterR.scaling = scaling, CounterR.barsAdditional = False, CounterR.perCoin = False}
      match r = case r of
        ReplacementEffect.CounterR c ->
          let p = CounterR.matching c
              whose = CounterPattern.whose p
              fs = Noun.conjuncts (CounterPattern.onWhat p) <> (Monad.guard (whose /= ControllerRelation.Related PlayerRelation.AnyPlayer) *> [Filter.HeldBy Holder.Controller whose])
           in Just ((CounterPattern.subject p, CounterPattern.whichKind p), (Noun.conjunction fs, CounterR.scaling c))
        _ -> Nothing
      isHolder = Maybe.isJust . holderOf
      holderOf f = case f of
        Filter.HeldBy Holder.Controller relation -> Just relation
        _ -> Nothing
      on = Grammar.choice [Damage.objects Noun.Permanent Oracle.Filter.Singular, Grammar.exactly Reference.self Filter.IsSource]
      -- The kind of counter, or none for any, and the same again.
      kinded :: (Maybe (CounterKind.CounterKind Keyword.Keyword) -> Grammar a) -> Grammar (Maybe (CounterKind.CounterKind Keyword.Keyword), a)
      kinded after = Grammar.choice (Grammar.partial (Just . (,) Nothing) (\(k, a) -> maybe (Just a) (const Nothing) k) (Grammar.before "counters" (after Nothing)) : fmap (\k -> Grammar.partial (Just . (,) (Just k)) (\(j, a) -> Monad.guard (j == Just k) *> Just a) (Grammar.before (Text.unpack (CounterWord.counterWord k) <> " counters") (after (Just k)))) CounterWord.counterKinds)
      its = Grammar.choice (Grammar.word "it" : fmap (Scope.rarely . Grammar.word) ["that creature", "that permanent", "that artifact"])
      many kind = case kind of
        Nothing -> [(Scaling.AddMore (Quantity.Literal 1), "that many plus one of each of those kinds of counters"), (Scaling.Multiply 2, "twice that many of each of those kinds of counters"), (Scaling.Multiply 2, "twice that many of those counters")]
        Just k -> let word = Text.unpack (CounterWord.counterWord k) <> " counters" in [(Scaling.AddMore (Quantity.Literal 1), "that many plus one " <> word), (Scaling.Multiply 2, "twice that many " <> word)]
      ending g = Grammar.partial (\(a, ()) -> Just a) (\a -> Just (a, ())) (Grammar.both g its)
      event opened verb kind = Grammar.partial (\((f, gate), scaling) -> Just (gate, (f, scaling))) (\(gate, (f, scaling)) -> Just ((f, gate), scaling)) (Grammar.both (Grammar.before opened (Grammar.both on timed)) (Grammar.before ", " (Grammar.after (ending (Grammar.choice (fmap (\(x, words_) -> Grammar.exactly (verb words_) x) (many kind)))) " instead")))
      forms =
        [ (CounterSubject.ByAnything, "one or more ", " would be put on ", (<> " are put on ")),
          (CounterSubject.ByPlayer (ControllerRelation.Related PlayerRelation.You), "you would put one or more ", " on ", \t -> "put " <> t <> " on "),
          (CounterSubject.ByEffect Nothing, "an effect would put one or more ", " on ", \t -> "it puts " <> t <> " on ")
        ]
      form (subject, opened, joint, verb) = Grammar.partial (\(kind, (gate, rest)) -> Just (gate, ((subject, kind), rest))) (\(gate, ((who, kind), rest)) -> Monad.guard (who == subject) *> Just (kind, (gate, rest))) (Grammar.before ("if " <> opened) (kinded (event joint verb)))
   in building make match (Grammar.choice (fmap form forms))

-- | "If you would put one or more counters on a permanent or player, put twice
-- that many of each of those kinds of counters on that permanent or player
-- instead" (CR 122.6).
multiplying :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
multiplying timed =
  let doubled = ReplacementEffect.CounterR CounterR.MkCounterR {CounterR.matching = CounterPattern.MkCounterPattern {CounterPattern.whichKind = Nothing, CounterPattern.subject = CounterSubject.ByPlayer (ControllerRelation.Related PlayerRelation.You), CounterPattern.whose = ControllerRelation.Related PlayerRelation.AnyPlayer, CounterPattern.onWhat = Filter.And [], CounterPattern.onWho = Just (ControllerRelation.Related PlayerRelation.AnyPlayer), CounterPattern.whichPlayerKind = Nothing}, CounterR.scaling = Scaling.Multiply 2, CounterR.barsAdditional = False, CounterR.perCoin = False}
   in happening timed "you would put one or more counters on a permanent or player" "put twice that many of each of those kinds of counters on that permanent or player instead" doubled

-- | "If you would roll one or more dice, instead roll that many dice plus one and
-- ignore the lowest roll" (CR 706.6).
rolling :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
rolling timed = happening timed "you would roll one or more dice" "instead roll that many dice plus one and ignore the lowest roll" (ReplacementEffect.DieRollR DieRollR.MkDieRollR {DieRollR.whose = ControllerRelation.Related PlayerRelation.You, DieRollR.rewrite = DieRollRewrite.ExtraIgnoring IgnoredRoll.Lowest})

-- | "If an opponent would begin an extra turn, that player skips that turn
-- instead" (CR 614.10), "if you would begin your draw step, you may skip that step
-- instead. If you do, you gain 2 life" (CR 614.10b).
elapsing :: Saying -> Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
elapsing saying timed =
  let make (phases, (_, rewrite)) = ReplacementEffect.PhaseR PhaseR.MkPhaseR {PhaseR.phases = phases, PhaseR.rewrite = rewrite}
      match r = case r of
        ReplacementEffect.PhaseR p -> Just (PhaseR.phases p, (noun (PhaseR.phases p), PhaseR.rewrite p))
        _ -> Nothing
      noun = Turn.called . PhasePattern.whichPhase
      run = Grammar.chunked (Grammar.word " and ") (instruction saying)
      skipped literal closing rewrite = Grammar.both (Grammar.before literal (Grammar.after (Grammar.choice (fmap (\t -> Grammar.exactly t t) ["turn", "step", "phase"])) " instead")) (Grammar.before closing rewrite)
      ways =
        Grammar.choice
          [ skipped "that player skips that " "" (Grammar.exactly "" PhaseRewrite.Skip),
            skipped "you may skip that " ". if you do, " (Grammar.embed (PhaseRewrite.MaySkipFor . Seq.fromList) (\r -> case r of PhaseRewrite.MaySkipFor es -> Just (Foldable.toList es); _ -> Nothing) run)
          ]
   in Grammar.mentioning " would begin " . building make match $
        Grammar.admitting (const (\(_, (phases, (name, _))) -> name == noun phases)) (occurring timed Turn.beginning ways)

-- | One event and what is done instead, in these words alone.
happening :: Timed -> String -> String -> Replacement -> Grammar (Maybe Condition.Type.Condition, Replacement)
happening timed event rewrite r = Grammar.partial (\(gate, ((), ())) -> Just (gate, r)) (\(gate, x) -> Monad.guard (x == r) *> Just (gate, ((), ()))) (occurring timed (Grammar.word event) (Grammar.word rewrite))

-- | "If ~ would be destroyed, regenerate it" (CR 701.19b).
spared :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
spared timed =
  let regenerated = ReplacementEffect.DestructionR DestructionR.MkDestructionR {DestructionR.matching = Nothing, DestructionR.rewrite = DestructionRewrite.Regenerate Seq.empty}
   in happening timed (Reference.self <> " would be destroyed") "regenerate it" regenerated

-- | "If ~ would enter, sacrifice two untapped lands instead. If you do, put ~
-- onto the battlefield. If you don't, put it into its owner's graveyard."
paying :: Timed -> Grammar (Maybe Condition.Type.Condition, Replacement)
paying timed =
  let make by (n, f) = ReplacementEffect.EntryR EntryR.MkEntryR {EntryR.matching = Filter.IsSource, EntryR.rewrite = EntryRewrite.PayToEnter PayToEnter.MkPayToEnter {PayToEnter.count = Integer.toNaturalSaturating n, PayToEnter.filter = f, PayToEnter.by = by}}
      match r = case r of
        ReplacementEffect.EntryR e | EntryRewrite.PayToEnter p <- EntryR.rewrite e -> Just (toInteger (PayToEnter.count p), PayToEnter.filter p)
        _ -> Nothing
      closing = " instead. If you do, put " <> Reference.self <> " onto the battlefield. If you don't, put it into its owner's graveyard"
      few kind = Grammar.choice [Grammar.partial (Just . (,) 1) (\(n, f) -> Monad.guard (n == 1) *> Just f) (Cost.articled kind), Grammar.both (Grammar.after Number.several " ") (Noun.filtered (Noun.phrase kind Oracle.Filter.Plural))]
      way verb kind by = Grammar.embed (make by) match (Grammar.before verb (Grammar.after (few kind) closing))
   in Grammar.partial (\(gate, ((), r)) -> Just (gate, r)) (\(gate, r) -> Just (gate, ((), r))) (occurring timed (Grammar.word (Reference.self <> " would enter")) (Grammar.choice [way "sacrifice " Noun.Permanent PayToEnterBy.Sacrificing, way "you may discard " Noun.Card PayToEnterBy.MayDiscarding]))

-- | A replacement effect an instruction creates for the turn (CR 614.3).
lasting :: Saying -> Grammar Effect
lasting saying =
  let make = lasts Duration.UntilEndOfTurn
      lasts duration uses r = Effect.Replace Replace.MkReplace {Replace.duration = duration, Replace.uses = uses, Replace.origin = ReplacementOrigin.Other, Replace.condition = Nothing, Replace.effect = r}
      match e = case e of
        Effect.Replace r -> Just (Replace.effect r)
        _ -> Nothing
      ungated = Grammar.admitting (const (not . ridden)) . Grammar.partial (\(gate, r) -> maybe (Just r) (const Nothing) gate) (Just . (,) Nothing)
      -- What an instruction's prevention adds, a prevention opcode carries (CR
      -- 615.5), with the targets it was given.
      ridden r = case r of
        ReplacementEffect.DamageR d -> not (Foldable.null (DamageR.riders d))
        _ -> False
      turn, untimed :: Timed
      turn = Grammar.exactly " this turn" Nothing
      untimed = Grammar.exactly "" Nothing
      arriving = Grammar.embed (\(duration, r) -> lasts duration Uses.Unlimited (PrintedReplacement.effect r)) (\e -> case e of Effect.Replace r -> Just (Replace.duration r, printed Set.empty (Nothing, Replace.effect r)); _ -> Nothing)
      -- "The next time you would draw a card this turn".
      nextDraw :: Grammar Replacement
      nextDraw = Grammar.embed (\rewrite -> ReplacementEffect.DrawR DrawR.MkDrawR {DrawR.whose = ControllerRelation.Related PlayerRelation.You, DrawR.exceptFirstInDrawStep = False, DrawR.firstEachTurn = False, DrawR.exceptFirstEachTurn = False, DrawR.sourceKeyword = Nothing, DrawR.sourceFilter = Nothing, DrawR.rewrite = rewrite}) (\r -> case r of ReplacementEffect.DrawR d -> Just (DrawR.rewrite d); _ -> Nothing) (Grammar.before "the next time you would draw a card this turn, " (undrawn saying))
   in Grammar.choice
        [ Grammar.embed (make Uses.Unlimited) match (ungated (replaced saying turn)),
          Grammar.embed (make Uses.Unlimited) match (Grammar.before "until end of turn, " (Grammar.choice [ungated (replaced saying untimed), floored])),
          Grammar.embed (make Uses.Once) match nextDraw,
          -- "Permanents enter tapped this turn" (CR 611.2c).
          arriving (Grammar.partial (Just . (,) Duration.UntilEndOfTurn) (\(duration, r) -> Monad.guard (duration == Duration.UntilEndOfTurn) *> Just r) (Grammar.after Static.arrival " this turn")),
          arriving (Grammar.partial (Just . (,) Duration.UntilEndOfTurn) (\(duration, r) -> Monad.guard (duration == Duration.UntilEndOfTurn) *> Just r) (Grammar.before "this turn, " Static.arrival)),
          arriving (Grammar.both Time.leading Static.arrival)
        ]

-- | "Damage can't be prevented", "combat damage that would be dealt by creatures
-- you control can't be prevented" (CR 615.12).
unpreventable :: Grammar PlayerStaticAbility.PlayerStaticAbility
unpreventable =
  let make (kind, f) = Static.binding PlayerRelation.AnyPlayer (PlayerEffect.DamageCantBePrevented (Prevention.matching kind f (Nothing, Nothing)))
      match a = case PlayerStaticAbility.effect a of
        PlayerEffect.DamageCantBePrevented p -> Just (DamagePattern.whichKind p, DamagePattern.whatSource p)
        _ -> Nothing
      by = Grammar.choice [Grammar.exactly "" (Filter.And []), Grammar.before " that would be dealt by " (Grammar.choice [Damage.dealers Oracle.Filter.Plural, Damage.itself, Damage.host])]
   in Grammar.embed make match (Grammar.after (Grammar.both Damage.kinded by) " can't be prevented")
