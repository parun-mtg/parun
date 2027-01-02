{-# LANGUAGE Safe #-}

-- Instructions as sentences and clauses (CR 608.2c), whatever they instruct: how
-- they join, what later ones speak of, and when they are done.
module Parun.Oracle.Syntax.Sentence where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Syntax.Changing as Changing
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Doing as Doing
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Return as Return
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Syntax.Turn as Turn
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Times as Times
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | What a clause instructs.
effects :: Clause.Clause Card.Card Ability -> [Effect]
effects = Foldable.toList . Clause.effects

-- | "You may".
may :: Optionality.Optionality
may = Optionality.Optional Reference.you MayPass.AllSeatsFirst

-- | Instructions as a clause of nothing else.
mandatory :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
mandatory = Grammar.embed (clause Optionality.Mandatory Nothing) (Just . effects)

-- | "You may" and instructions, as a clause of nothing else.
offered :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
offered = Grammar.embed (clause may Nothing) (Just . effects) . Grammar.before "you may "

-- | One clause, then another.
two :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
two g h = Grammar.partial (\(a, b) -> Just [a, b]) (\cs -> case cs of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both g h)

-- | Instructions, and what X is in them.
defining :: Grammar [Effect] -> Grammar [Effect]
defining g = Grammar.choice [Count.defining (SharedAmount.bind SharedAmount.counted) SharedAmount.unbind g, drawing g]

-- | Instructions whose X is drawn before them: "tap X creatures, where X is a
-- number from 0 to 5 chosen at random" (CR 701.9b).
drawing :: Grammar [Effect] -> Grammar [Effect]
drawing g =
  let slot = SlotName.MkSlotName (Text.pack "number")
      drawn (least, most) = Effect.ChooseNumber (ChooseNumber.MkChooseNumber slot least (Just (Quantity.Literal most)) (PlayerRef.Relative PlayerRelation.You) CardSelection.AtRandom)
      bounds e = case e of
        Effect.ChooseNumber (ChooseNumber.MkChooseNumber _ least (Just (Quantity.Literal most)) _ _) | drawn (least, most) == e -> Just (least, most)
        _ -> Nothing
      opening = ", where x is a number from "
      clause_ =
        Grammar.partial
          (\(least, most) -> fmap (\n -> (n, most)) (Integer.toNatural least))
          (\(least, most) -> Just (toInteger least, most))
          (Grammar.before ", where X is a number from " (Grammar.after (Grammar.both (Grammar.after Grammar.digits " to ") Grammar.digits) " chosen at random"))
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            Monad.guard (Text.isInfixOf (Text.pack opening) t)
            (es, after, rest) <- Grammar.parse g s {Scope.defined = Just (Quantity.InSlot slot)} t
            (range, _, end) <- Grammar.parse clause_ after rest
            pure (drawn range : es, after {Scope.defined = Nothing, Scope.spent = True}, end),
          Grammar.render = \s whole -> do
            e : es <- [whole]
            range <- foldMap pure (bounds e)
            (t, after) <- Grammar.render g s es
            Monad.guard (Scope.defined after == Just (Quantity.InSlot slot))
            (closing, _) <- Grammar.render clause_ after range
            [(t <> closing, after {Scope.defined = Nothing})]
        }

-- | A sentence that says what its X is, and one after it with that X: "It deals
-- X damage to each opponent, where X is the number of artifacts you control. You
-- gain X life" (CR 107.3i).
carrying :: Grammar [Effect] -> Grammar [Effect]
carrying g =
  let clause_ = Text.pack ", where x is "
      apart = Reference.apart ". "
      undefine s = s {Scope.defined = Nothing}
      mentions = Foldable.elem (Text.pack "x") . Text.split (not . Char.isAlphaNum)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            Monad.guard (mentions (Text.concat (drop 1 (Text.splitOn (Text.pack ". ") (snd (Text.breakOn clause_ t))))))
            (_, before, rest) <- Grammar.parse g s {Scope.known = Scope.Announced} t
            closing <- foldMap pure (Text.stripPrefix clause_ rest)
            (q, _, end) <- Grammar.parse Count.amount before closing
            (a, after, again) <- Grammar.parse g s {Scope.defined = Just q} t
            Monad.guard (again == rest)
            ((), next, more) <- Grammar.parse apart after end
            (b, final, left) <- Grammar.parse g next {Scope.defined = Just q} more
            Monad.guard (mentions (Text.dropEnd (Text.length left) more))
            pure (SharedAmount.bind SharedAmount.counted q (a <> b), (undefine final) {Scope.spent = True}, left),
          Grammar.render = \s whole -> do
            (q, es) <- foldMap pure (SharedAmount.unbind whole)
            (a, b) <- fmap (\n -> splitAt n es) [1 .. Foldable.length es - 1]
            (t1, s1) <- Grammar.render g s a
            Monad.guard (Scope.defined s1 == Just q)
            (t2, _) <- Grammar.render Count.amount s1 q
            (t3, s2) <- Grammar.render apart s1 ()
            (t4, s3) <- Grammar.render g s2 {Scope.defined = Just q} b
            pure (t1 <> Text.pack ", where X is " <> t2 <> t3 <> t4, undefine s3)
        }

-- | Whether a clause draws as many as it did something to, which an offer could
-- not judge (CR 121.2b).
recounting :: Clause.Clause Card.Card Ability -> Bool
recounting c =
  let counted e = case e of
        Effect.Discard (Discard.AnyNumber d) -> foldMap (\slot -> [Quantity.BoundCount slot]) (AnyNumberDiscard.discarded d)
        Effect.Sacrifice x -> foldMap (\slot -> [Quantity.InSlot slot]) (SacrificeEffect.sacrificed x)
        Effect.RemoveCounters x -> foldMap (\slot -> [Quantity.InSlot slot]) (RemoveCounters.tally x)
        Effect.RemoveCountersAmong x -> foldMap (\slot -> [Quantity.InSlot slot]) (RemoveCountersAmong.tally x)
        _ -> []
      drawn e = case e of
        Effect.Draw d -> [Draw.quantity d]
        _ -> []
   in Foldable.any (\q -> Foldable.elem q (Foldable.concatMap counted (effects c))) (Foldable.concatMap drawn (effects c))

-- | Whether this is only to be done later.
isLater :: Effect -> Bool
isLater e = case e of
  Effect.ArmDelayedTrigger _ -> True
  _ -> False

-- | Whether this puts something onto the battlefield. Exiled instead, a card was
-- not returned (CR 614.6), which the ability cannot tell:
-- "cr-603-12-back-for-more-s-creature-exiled-instead-fights-nothing".
enters :: Effect -> Bool
enters e = case e of
  Effect.MoveToZone m -> MoveToZone.zone m == Zone.Battlefield
  _ -> False

-- | How long the first of the pieces instructions are said in may be: "add
-- {G}{G}" is never two, which would double the wordings with each mana.
cuts :: [Effect] -> [Int]
cuts es =
  let symbol e = case e of
        Effect.AddMana a | ManaProduction.OfType _ <- ManaAddition.production a -> Just (ManaAddition.restriction a, ManaAddition.count a)
        _ -> Nothing
      joined a b = Maybe.isJust (symbol a) && symbol a == symbol b
   in Grammar.between (\a b -> Changing.separable a b && not (joined a b)) es

-- | A clause with nothing but effects, taken or not as told.
clause :: Optionality.Optionality -> Maybe IfTaken.IfTaken -> [Effect] -> Clause.Clause Card.Card Ability
clause optionality taken es =
  Clause.MkClause
    { Clause.ifTaken = taken,
      Clause.condition = Nothing,
      Clause.orElse = Nothing,
      Clause.optionality = optionality,
      Clause.payGate = Nothing,
      Clause.simultaneous = False,
      Clause.effects = Seq.fromList es
    }

-- | One, then what the words of the other depend on it for.
against :: Grammar a -> (a -> Grammar b) -> Grammar (a, b)
against first second =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.followed (Grammar.opens first) Grammar.anything,
      Grammar.parse = \s t -> do
        (a, s1, t1) <- Grammar.parse first s t
        (b, s2, t2) <- Grammar.parse (second a) s1 t1
        pure ((a, b), s2, t2),
      Grammar.render = \s (a, b) -> do
        (t1, s1) <- Grammar.render first s a
        (t2, s2) <- Grammar.render (second a) s1 b
        pure (t1 <> t2, s2)
    }

-- | One, then another of which the first was not done, so that what is named and
-- where the cards looked at are is as before it.
undone :: Grammar a -> Grammar b -> Grammar (a, b)
undone first second =
  let before_ s after = after {Scope.pile = Scope.pile s, Scope.exiled = Scope.exiled s, Scope.adrift = Scope.adrift s, Scope.risen = Scope.risen s, Scope.antecedent = if Foldable.null (Scope.antecedent s) then Scope.antecedent after else Scope.antecedent s, Scope.called = if Foldable.null (Scope.antecedent s) then Scope.called after else Scope.called s, Scope.plural = if Foldable.null (Scope.antecedent s) then Scope.plural after else Scope.plural s}
   in Grammar.expecting
        (Grammar.opens second)
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens first,
            Grammar.parse = \s t -> do
              (a, s1, t1) <- Grammar.parse first s t
              (b, s2, t2) <- Grammar.parse second (before_ s s1) t1
              pure ((a, b), s2, t2),
            Grammar.render = \s (a, b) -> do
              (t1, s1) <- Grammar.render first s a
              (t2, s2) <- Grammar.render second (before_ s s1) b
              pure (t1 <> t2, s2)
          }

-- | An instruction said again in another amount alone: "it deals 4 damage",
-- "that creature gets -4/-4", "create five of those tokens", "create X of those
-- tokens".
revised :: [Effect] -> Grammar [Effect]
revised es =
  let amounted q = traverse (SharedAmount.amounts (const (Just q))) es
      stated e = case e of
        Effect.DealDamage d | [p] <- Foldable.toList (DealDamage.parts d) -> Just (DamagePart.quantity p)
        Effect.Create c | Foldable.null (Create.also c) -> Just (Create.quantity c)
        Effect.CreateCopy c -> Just (CreateCopy.quantity c)
        _ -> Nothing
      copies n = case es of
        [Effect.CreateCopy c] -> Just [Effect.CreateCopy c {CreateCopy.quantity = n}]
        _ -> amounted n
      said = Grammar.partial copies (\others -> case others of [e] | Just n <- stated e, copies n == Just others -> Just n; _ -> Nothing)
      tokens = Grammar.before "create " (Grammar.after (Grammar.choice [Number.literal Number.several, Number.x]) " of those tokens")
   in case es of
        [Effect.DealDamage d] | Foldable.length (DealDamage.parts d) == 1 -> said (Grammar.choice (fmap (\who -> Grammar.before (who <> " deals ") (Grammar.after (Number.literal Grammar.digits) " damage")) ["it", Reference.self]))
        [Effect.Create c] | Foldable.null (Create.also c) -> said tokens
        -- What each was then, not one the player has sacrificed.
        [Effect.PlayerSacrifices x] | PlayerSacrifices.quantity x == Quantity.Literal 1 -> Grammar.partial (\n -> Just [Effect.PlayerSacrifices x {PlayerSacrifices.quantity = Quantity.Literal n}]) (\others -> case others of [Effect.PlayerSacrifices y] | Quantity.Literal n <- PlayerSacrifices.quantity y, y == x {PlayerSacrifices.quantity = Quantity.Literal n} -> Just n; _ -> Nothing) (Grammar.before "that player sacrifices " (Grammar.after Number.several " of those creatures of their choice"))
        [Effect.CreateCopy _] -> said tokens
        -- For as long as the first change.
        [Effect.ModifyTarget x]
          | Modification.ModifyPowerToughness _ <- ModifyTarget.modification x,
            ObjectRef.InSlot slot <- ModifyTarget.ref x ->
              let changed :: (Quantity.Quantity, Quantity.Quantity) -> Effect
                  changed (p, t) = Effect.ModifyTarget x {ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t)}
               in Grammar.partial
                    (\(on, change) -> Monad.guard (on == slot) *> Just [changed change])
                    (\others -> case others of [Effect.ModifyTarget y] | Modification.ModifyPowerToughness c <- ModifyTarget.modification y, change <- (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c), changed change == Effect.ModifyTarget y -> Just (slot, change); _ -> Nothing)
                    (Grammar.both (Grammar.after Reference.that " gets ") Number.change)
        _ -> Grammar.choice []

-- | Sentences written first with what Oracle text says in one breath in one:
-- changes to the same thing, a loss of life and then a gain, a draw and then a
-- discard, a number and what reads it.
inBreaths :: Grammar [Effect] -> Grammar [Effect] -> Grammar [Effect]
inBreaths sentence g =
  let joined a b = case (a, b) of
        (Effect.ModifyTarget x, Effect.ModifyTarget y) -> ModifyTarget.ref x == ModifyTarget.ref y
        (Effect.LoseLife _, Effect.GainLife _) -> True
        (Effect.Draw d, Effect.Discard (Discard.Counted c)) -> Draw.player d == CountedDiscard.player c
        -- A number has no words but those of what reads it.
        (Effect.BindAmount _, _) -> True
        _ -> False
      breath e said = case said of
        (next : more) : others | joined e next -> (e : next : more) : others
        _ -> [e] : said
      spoken s groups = case groups of
        [] -> []
        [es] -> Grammar.render sentence s es
        es : rest -> do
          (t1, s1) <- Grammar.render sentence s es
          (t2, s2) <- Grammar.render (Reference.apart ". ") s1 ()
          (t3, s3) <- spoken s2 rest
          pure (t1 <> t2 <> t3, s3)
   in g {Grammar.render = \s es -> spoken s (Foldable.foldr breath [] es) <> Grammar.render g s es}

-- | One instruction, or the same "at the beginning of the next end step" (CR
-- 603.7), which announces no target of its own.
postponing :: Grammar [Effect] -> Grammar [Effect]
postponing g =
  let whole es = payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory [Mode.MkMode {Mode.clauses = Seq.singleton (clause Optionality.Mandatory Nothing es), Mode.targetSlots = Map.empty}]
      moment = Time.later
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            now@(es, after, rest) <- Grammar.parse g s t
            pure now <> do
              -- What chance decides then is asked of then, by sentences this would
              -- leave behind.
              Monad.guard (Foldable.length es == 1 && Scope.slots after == Scope.slots s && Scope.filled after == Scope.filled s && Scope.chance after == Scope.chance s)
              (when_, final, end) <- Grammar.parse moment after rest
              pure ([Reflexive.delay when_ Nothing (whole es)], final, end),
          Grammar.render = \s es -> case es of
            [e]
              | Just (when_, m) <- Reflexive.delayed e,
                [x] <- Foldable.toList (Modal.modes m),
                [c] <- Foldable.toList (Mode.clauses x),
                let inner = Foldable.toList (Clause.effects c),
                -- Of two it might be said of the second alone.
                Foldable.length inner == 1,
                m == whole inner -> do
                  (t1, s1) <- Grammar.render g s inner
                  (t2, s2) <- Grammar.render moment s1 when_
                  pure (t1 <> t2, s2)
            _ -> Grammar.render g s es
        }

-- | "Return it to the battlefield at the beginning of the next end step and you
-- skip your next draw step", which does not wait (CR 614.10).
foregoing :: Grammar [Effect] -> Grammar [Effect]
foregoing g =
  let postponed = Grammar.admitting (const (Foldable.all isLater)) (postponing g)
      skip = Turn.skipping "skip" "your" Reference.you
   in Grammar.mentioning " and you skip " $
        Grammar.partial (\(es, e) -> Just (es <> [e])) (\es -> case es of [a, b@(Effect.SkipPhase _)] | isLater a -> Just ([a], b); _ -> Nothing) (Grammar.both postponed (Grammar.before " and you " skip))

-- | "Exile it at end of combat, then return it to the battlefield transformed
-- under your control": both are done then, by one delayed ability (CR 603.7).
rebounding :: Grammar Effect
rebounding =
  let make ((ref, moment), riders) = Reflexive.delay moment Nothing (payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory [Mode.MkMode {Mode.clauses = Seq.singleton (clause Optionality.Mandatory Nothing (Move.departing ref <> back riders)), Mode.targetSlots = Map.empty}])
      back riders = case Move.moving Zone.Battlefield Nothing LibraryPlacement.defaultValue (ObjectRef.InSlot Move.goneSlot) of
        Effect.MoveToZone m -> [Effect.MoveToZone m {MoveToZone.riders = riders}]
        e -> [e]
      match e = do
        (moment, m) <- Reflexive.delayed e
        case foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) (Modal.modes m) of
          [Effect.MoveToZone a, Effect.MoveToZone b] -> Just ((MoveToZone.ref a, moment), MoveToZone.riders b)
          _ -> Nothing
      named = Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it"))
   in Grammar.mentioning ", then return it to the battlefield" . Reference.forgetting . Grammar.embed make match $
        Grammar.both (Grammar.both (Grammar.before "exile " named) Time.later) (Grammar.before ", then return it to the battlefield" (Return.riding False Oracle.Filter.Singular))

-- | A clause that arms no delayed ability: an "if" after one is asked by it, as
-- it resolves (CR 603.7).
present :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
present = Grammar.admitting (const (Foldable.all (Maybe.isNothing . Reflexive.deferred) . Clause.effects))

-- | "At the beginning of the next end step, return that card to the battlefield":
-- a delayed ability of one sentence (CR 603.7), whose targets are its own. Given
-- the words for when.
awaiting :: Grammar Time.Moment -> Grammar (Clause.Clause Card.Card Ability) -> Grammar Effect
awaiting moment g = contingent moment (Grammar.exactly "" Nothing) (alone g)

-- | One clause, as all of them.
alone :: Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
alone = Grammar.partial (Just . pure) (\cs -> case cs of [c] -> Just c; _ -> Nothing)

-- | 'awaiting', of any clauses, after the words for the condition checked with
-- the event (CR 603.4).
contingent :: Grammar Time.Moment -> Grammar (Maybe Condition.Condition) -> Grammar [Clause.Clause Card.Card Ability] -> Grammar Effect
contingent moment gate g =
  let whole x = payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory [x]
      single m = case Foldable.toList (Modal.modes m) of
        [x] | m == whole x -> Just x
        _ -> Nothing
      -- What is named only then is not named after it.
      restored s x after = (left x s) {Scope.supply = Scope.supply after, Scope.unread = Scope.unread after, Scope.filled = Scope.filled after}
      -- "It gains haste", after what returns "it" to the battlefield, is of what was
      -- returned, and nothing the words before named (CR 400.7).
      left x s = if Foldable.any (Foldable.any enters . Clause.effects) (Mode.clauses x) then s {Scope.antecedent = []} else s
      apart_ = Grammar.MkGrammar {Grammar.opens = Grammar.opens (moded g), Grammar.parse = \s t -> fmap (\(x, after, rest) -> (x, restored s x after, rest)) (Grammar.parse (moded g) s t), Grammar.render = \s x -> fmap (fmap (restored s x)) (Grammar.render (moded g) s x)}
   in Grammar.partial
        (\((when_, c), x) -> Just (Reflexive.delay when_ c (whole x)))
        (Reflexive.deferred Monad.>=> (\(when_, c, m) -> fmap ((,) (when_, c)) (single m)))
        (Grammar.both (Grammar.both moment gate) apart_)

-- | A clause and the sentences after it that speak of what it filled a slot
-- with, which are a part of it: "you may return target creature card from your
-- graveyard to the battlefield. That creature gains haste".
continued :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
continued =
  let -- What was done "this way" is asked of whether or not it was.
      new s after = Set.difference (Scope.unread after) (Set.union (Scope.unread s) (Set.fromList (foldMap (pure . fst) (Scope.culled after) <> fmap Scope.done (Scope.deeds after))))
   in continuing id new (\s after -> Set.difference (Scope.filled after) (Scope.filled s))

-- | A clause of an ability and the sentences after it that speak of what its
-- event befell, which no words outside it could: "put a +1/+1 counter on it. It
-- gains trample until end of turn".
enduring :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
enduring =
  let befell s _ = Set.fromList (filter (\slot -> slot /= Target.selfSlot && Foldable.notElem slot (Scope.targeted s)) (Scope.antecedent s <> Scope.befallen s))
   in continuing (const Set.empty) befell befell

-- | 'continued', given which of the slots spoken of by none are still to be, and
-- the slots the sentences speak of, parsing and rendering.
continuing :: (Set.Set SlotName.SlotName -> Set.Set SlotName.SlotName) -> (Scope.Scope -> Scope.Scope -> Set.Set SlotName.SlotName) -> (Scope.Scope -> Scope.Scope -> Set.Set SlotName.SlotName) -> Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
continuing owed new made sentence g =
  let also c es = c {Clause.effects = Clause.effects c <> Seq.fromList es}
      next = Grammar.both (Grammar.choice (fmap Reference.apart [". ", ". then "])) sentence
      -- Each sentence speaks of one of them.
      spoken slots after = after {Scope.unread = Set.union slots (Scope.unread after)}
      heard slots after = not (Set.isSubsetOf slots (Scope.unread after))
      done slots left after = after {Scope.unread = Set.union (owed left) (Set.difference (Scope.unread after) slots)}
      parsing slots left (c, after, rest) = do
        ((_, es), after1, rest1) <- Grammar.parse next (spoken slots after) rest
        Monad.guard (heard slots after1)
        let now = (also c es, after1, rest1)
            left1 = Set.intersection left (Scope.unread after1)
        pure (left1, now) <> parsing slots left1 now
      rendering slots left (t, after) es = do
        n <- [1 .. Foldable.length es]
        let (first, more) = splitAt n es
        (t1, after1) <- Grammar.render next (spoken slots after) ((), first)
        Monad.guard (heard slots after1)
        let left1 = Set.intersection left (Scope.unread after1)
            now = (t <> t1, after1)
        if Foldable.null more then [(left1, now)] else rendering slots left1 now more
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            now@(_, after, _) <- Grammar.parse g s t
            let slots = new s after
            pure now <> do
              Monad.guard (not (Set.null slots))
              (left, (c, final, end)) <- parsing slots slots now
              pure (c, done slots left final, end),
          Grammar.render = \s c -> do
            let es = Foldable.toList (Clause.effects c)
            n <- [1 .. max 1 (Foldable.length es)]
            let (first, more) = splitAt n es
            now@(_, after) <- Grammar.render g s c {Clause.effects = Seq.fromList first}
            let slots = made s after
            if Foldable.null more
              then [now]
              else do
                Monad.guard (not (Set.null slots))
                (_, (t, final)) <- rendering slots slots now more
                [(t, final)]
        }

-- | Words that name nothing for the words after them but what was named before
-- them, and that leave nothing they filled a slot with unspoken of, but for what
-- was done "this way", which may be asked of what was done at all.
sealing :: Grammar a -> Grammar a
sealing g =
  let forgotten s after =
        let new = Set.difference (Scope.filled after) (Scope.filled s)
         in after {Scope.antecedent = filter (\slot -> Set.notMember slot new) (Scope.antecedent after), Scope.exiled = Monad.mfilter (\(slot, _) -> Set.notMember slot new) (Scope.exiled after)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, forgotten s after, rest)) (Monad.mfilter (\(_, after, _) -> Set.isSubsetOf (Set.difference (Scope.unread after) (Set.union (Scope.awaited after) (Set.fromList (foldMap (pure . fst) (Scope.culled after) <> fmap Scope.done (Scope.deeds after))))) (Scope.unread s)) (Grammar.parse g s t)),
          Grammar.render = \s a -> fmap (fmap (forgotten s)) (Grammar.render g s a)
        }

-- | "You draw X cards, where X is the mana value of a commander you own on the
-- battlefield or in the command zone": one of them, where there are two (CR
-- 903.3), chosen before anything is done with its number.
commanded :: Grammar [Effect] -> Grammar [Effect]
commanded g =
  let commanders = SlotName.MkSlotName (Text.pack "commanders")
      places = Filter.Or [Filter.IsInZone Zone.Battlefield, Filter.IsInZone Zone.Command]
      bind objects slot = Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = objects, BindObjects.slot = slot, BindObjects.act = Nothing}
      binds = [bind (ObjectRef.EachCard (Noun.conjunction (Noun.conjuncts Noun.commander <> [places]))) commanders, bind (ObjectRef.ChosenCardFromAmong (Pile.amongst commanders HowMany.one (Filter.And []))) PhraseBook.chosenCommander]
      asks = Text.isInfixOf (Text.pack " the mana value of a commander you own ")
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(es, after, rest) -> (if asks (Text.dropEnd (Text.length rest) t) then binds <> es else es, after, rest)) (Grammar.parse g s t),
          Grammar.render = \s es -> case List.stripPrefix binds es of
            Just more -> filter (asks . fst) (Grammar.render g s more)
            Nothing -> filter (not . asks . fst) (Grammar.render g s es)
        }

-- | "You gain half X life and draw half X cards. Round down each time" (CR
-- 107.1a).
rounding :: Grammar [Effect] -> Grammar [Effect]
rounding g =
  let ways = [(". round up each time", Rounding.Up), (". round down each time", Rounding.Down)]
      halves e = Const.getConst (SharedAmount.amounts (\q -> Const.Const (case q of Quantity.Arithmetic (Arithmetic.Quotient x) | Quotient.divisor x == Quantity.Literal 2 -> [Quotient.rounding x]; _ -> [])) e)
      within r s = s {Scope.rounding = Just r}
      left s = fmap (\after -> after {Scope.rounding = Scope.rounding s})
      said (literal, r) =
        let whole = Grammar.after g literal
         in Grammar.mentioning
              literal
              whole
                { Grammar.parse = \s t -> fmap (\(es, after, rest) -> (es, after {Scope.rounding = Scope.rounding s}, rest)) (Grammar.parse whole (within r s) t),
                  Grammar.render = \s es -> let found = Foldable.concatMap halves es in Monad.guard (Foldable.length found > 1 && Foldable.all (== r) found) *> fmap (left s) (Grammar.render whole (within r s) es)
                }
   in Grammar.choice (fmap said ways)

-- | "For each creature you control, create a 1/1 white Soldier creature token and
-- you gain 1 life": each instruction as many times over as there are, where "it"
-- would be one of them, and "that opponent" each in turn.
overall :: Grammar [Effect] -> Grammar [Effect]
overall g =
  let make (q, es) = fmap (SharedAmount.bind SharedAmount.counted q) (traverse (scale q) es)
      match es = case SharedAmount.unbind es of
        Just (q, counting) -> fmap ((,) q) (traverse (unscale q) counting)
        Nothing -> do
          q <- Maybe.listToMaybe es >>= Maybe.listToMaybe . amount
          let one = case q of
                Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal _) n)) -> n
                _ -> q
          fmap ((,) one) (traverse (unscale one) es)
      amount :: Effect -> [Quantity.Quantity]
      amount e = case e of
        Effect.ModifyTarget m | Modification.ModifyPowerToughness c <- ModifyTarget.modification m -> foldMap (pure . snd) (Count.unresized (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c))
        Effect.TakeExtraTurn x -> [TakeExtraTurn.count x]
        _ -> Const.getConst (SharedAmount.amounts (Const.Const . pure) e)
      -- "For each five counters removed this way".
      batched =
        Grammar.embed
          (\(n, q) -> Quantity.Arithmetic (Arithmetic.Quotient Quotient.MkQuotient {Quotient.rounding = Rounding.Down, Quotient.quantity = q, Quotient.divisor = Quantity.Literal n}))
          (\q -> case q of Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient _ m (Quantity.Literal n))) -> Just (n, m); _ -> Nothing)
          (Grammar.both (Grammar.after Number.several " ") (Grammar.after (Count.counting Oracle.Filter.Plural) ", "))
      unnamed s = s {Scope.antecedent = [], Scope.befallen = [], Scope.gathered = Nothing}
      -- "That player" is none of several counted, but whoever was named before
      -- any objects are.
      crowd q = case q of
        Quantity.Count c | Scope.Type.OverPlayers _ <- Count.Type.scope c -> True
        _ -> False
      nobody s = s {Scope.person = Nothing}
      body among = Reference.supposing (if among then nobody . unnamed else unnamed) g
      each = Grammar.choice [Grammar.after (Count.counting Oracle.Filter.Singular) ", ", Grammar.exactly "opponent, " Count.opponents, batched]
      of_ among = Grammar.both (Grammar.before "for each " (Grammar.admitting (const ((== among) . crowd)) each)) (body among)
   in Grammar.partial make (\es -> Monad.mfilter ((== Just es) . make) (match es)) (Grammar.choice (fmap of_ [False, True]))

-- | An instruction so many times over, where that is one instruction of as much.
-- Damage dealt so many times is not.
scale :: Quantity.Quantity -> Effect -> Maybe Effect
scale q e =
  let times n = case n of
        Quantity.Literal 1 -> Just q
        Quantity.Literal k | k > 1 -> Just (Count.times k q)
        _ -> Nothing
   in case e of
        Effect.ModifyTarget m | Modification.ModifyPowerToughness c <- ModifyTarget.modification m -> do
          (p, t) <- Count.resized id ((ModifyPowerToughness.power c, ModifyPowerToughness.toughness c), q)
          Just (Effect.ModifyTarget m {ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t)})
        Effect.TakeExtraTurn x -> fmap (\n -> Effect.TakeExtraTurn x {TakeExtraTurn.count = n}) (times (TakeExtraTurn.count x))
        _ -> Monad.guard (scalable e) *> SharedAmount.amounts times e

unscale :: Quantity.Quantity -> Effect -> Maybe Effect
unscale q e =
  let once n = case n of
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal k) m)) | m == q -> Just (Quantity.Literal k)
        _ -> Monad.guard (n == q) *> Just (Quantity.Literal 1)
   in case e of
        Effect.ModifyTarget m | Modification.ModifyPowerToughness c <- ModifyTarget.modification m -> do
          ((p, t), n) <- Count.unresized (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c)
          Monad.guard (n == q) *> Just (Effect.ModifyTarget m {ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t)})
        Effect.TakeExtraTurn x -> fmap (\n -> Effect.TakeExtraTurn x {TakeExtraTurn.count = n}) (once (TakeExtraTurn.count x))
        _ -> Monad.guard (scalable e) *> SharedAmount.amounts once e

scalable :: Effect -> Bool
scalable e = case e of
  Effect.AddMana _ -> True
  Effect.Create c -> Foldable.null (Create.also c)
  Effect.Draw _ -> True
  Effect.GainLife _ -> True
  Effect.PutCounters p -> Foldable.null (PutCounters.also p)
  _ -> False

-- | Whether a clause is a player's to take or leave, or to pay for.
voluntary :: Clause.Clause Card.Card Ability -> Bool
voluntary c = Clause.optionality c /= Optionality.Mandatory || Maybe.isJust (Clause.payGate c) || Foldable.any (\e -> case e of Effect.PayAny _ -> True; _ -> False) (Clause.effects c)

payload :: ModeSelection.ModeSelection -> ModeMemory.ModeMemory -> [Mode.Mode Card.Card Ability] -> Modal.Modal Card.Card Ability
payload selection memory modes = Modal.MkModal {Modal.modes = Seq.fromList modes, Modal.selection = selection, Modal.memory = memory, Modal.listing = ModeListing.Bulleted, Modal.shared = Seq.empty}

-- | Clauses with the target slots their words announce.
moded :: Grammar [Clause.Clause Card.Card Ability] -> Grammar (Mode.Mode Card.Card Ability)
moded g =
  let -- Each slot filled in here has been read.
      settled s (_, after, _) = Set.isSubsetOf (Scope.unread after) (Scope.unread s)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(cs, after, rest) -> (Mode.MkMode {Mode.clauses = Seq.fromList cs, Mode.targetSlots = Scope.slots after}, after, rest)) (Monad.mfilter (settled s) (Grammar.parse g s {Scope.slots = Map.empty} t)),
          Grammar.render = \s m -> do
            (t, after) <- Grammar.render g s {Scope.slots = Mode.targetSlots m} (Foldable.toList (Mode.clauses m))
            -- A slot the words never announced would be lost.
            Monad.guard (Map.null (Scope.slots after))
            pure (t, after)
        }

-- | Whether the first thing done is to roll a die.
rolling :: [Clause.Clause Card.Card Ability] -> Bool
rolling cs = case Foldable.toList . Clause.effects =<< take 1 cs of
  Effect.RollDie _ : _ -> True
  _ -> False

-- | "Choose target creature." and what is done with it, where nothing done with
-- it says "target creature" itself, unless the text wanted is so or a die says
-- what that is.
choosing :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
choosing g = Grammar.choice [choosingOne g, choosingTwo g, choosingAlike g, conceding g]

-- | "Choose two target creatures controlled by the same player."
choosingAlike :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
choosingAlike g =
  let pair = Grammar.before "choose " (Grammar.after Reference.compatriots ". ")
   in Grammar.mentioning " controlled by the same " $
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens pair,
            Grammar.parse = \s t -> do
              (_, after, rest) <- Grammar.parse pair s t
              Grammar.parse g after rest,
            Grammar.render = \s a -> do
              [x, y] <- [Map.keys (Scope.slots s)]
              slots <- [(x, y), (y, x)]
              (t1, s1) <- Grammar.render pair s slots
              (t2, s2) <- Grammar.render g s1 a
              pure (t1 <> t2, s2)
          }

-- | "An opponent chooses target creature they control." and what is done with it,
-- another player choosing the target (CR 601.2c).
conceding :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
conceding g =
  let seat = SlotName.MkSlotName (Text.pack "chooser")
      someone = SlotChooser.MkSlotChooser (PlayerRef.Relative PlayerRelation.Opponent) (Just seat)
      person slot = SlotChooser.MkSlotChooser (PlayerRef.InSlot slot) Nothing
      who =
        Grammar.choice
          [ Reference.noting (\_ s -> s {Scope.chooser = Just seat, Scope.person = Nothing, Scope.whom = Nothing}) (Grammar.exactly "an opponent" someone),
            Reference.noting (\c s -> s {Scope.chooser = seated c}) (Grammar.partial (Just . person) (\c -> Monad.mfilter ((== c) . person) (seated c)) Reference.thatPlayer)
          ]
      seated c = case SlotChooser.player c of
        PlayerRef.InSlot slot -> Just slot
        _ -> Nothing
      by c slot = slot {TargetSlot.chooser = c}
      target c = Grammar.choice (Reference.targetPermanent Oracle.Filter.Singular : foldMap (pure . rival) (seated c))
      left s after = after {Scope.chooser = Scope.chooser s}
   in Grammar.mentioning " chooses target " $
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens who,
            Grammar.parse = \s t -> do
              (c, s1, t1) <- Grammar.parse (Grammar.after who " chooses ") s t
              (slot, s2, t2) <- Grammar.parse (Grammar.after (target c) ". ") s1 t1
              Grammar.parse g (left s s2) {Scope.slots = Map.adjust (by (Just c)) slot (Scope.slots s2)} t2,
            Grammar.render = \s a -> do
              (slot, held) <- Map.toList (Scope.slots s)
              c <- Foldable.toList (TargetSlot.chooser held)
              (t1, s1) <- Grammar.render (Grammar.after who " chooses ") s {Scope.slots = Map.adjust (by Nothing) slot (Scope.slots s)} c
              (t2, s2) <- Grammar.render (Grammar.after (target c) ". ") s1 slot
              (t3, s3) <- Grammar.render g (left s s2) a
              pure (t1 <> t2 <> t3, s3)
          }

-- | "Target player who controls more creatures than they do and is their
-- opponent", of the player choosing, who is "the first player" after it.
rival :: SlotName.SlotName -> Grammar SlotName.SlotName
rival chooser =
  let filtered f = TargetSlot.required Pool.Players (Just (Filter.FromPerspective (FilterPerspective.OfBound chooser) (Filter.And [Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent), f])))
      match slot = case TargetSlot.filter slot of
        Just (Filter.FromPerspective _ (Filter.And [_, f])) -> Just f
        _ -> Nothing
      permanents = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      cards = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)
      more = ControlMargin.MoreThanYou 1
      fewer = ControlMargin.FewerThanYou 1
      margin =
        Grammar.choice
          [ Grammar.embed (Filter.Controls more) (\f -> case f of Filter.Controls _ x -> Just x; _ -> Nothing) (Grammar.before "who controls more " (Grammar.after permanents " than they do")),
            Grammar.exactly "who has more life than they do" (Filter.HasLife more),
            Grammar.exactly "who has more cards in hand than they do" (Filter.CardsInZone Zone.Hand more (Filter.And [])),
            Grammar.embed (Filter.CardsInZone Zone.Graveyard fewer) (\f -> case f of Filter.CardsInZone _ _ x -> Just x; _ -> Nothing) (Grammar.before "whose graveyard has fewer " (Grammar.after cards " in it than their graveyard does"))
          ]
   in Reference.noting (\slot s -> s {Scope.ranked = Just (chooser, slot), Scope.person = Nothing}) $
        Reference.announced (Grammar.embed filtered match (Grammar.before "target player " (Grammar.after margin " and is their opponent")))

-- | "Choose target creature you control and target creature you don't control.",
-- whom the words after call "the creature you control" and "the creature you
-- don't control".
choosingTwo :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
choosingTwo g =
  let one = Reference.targetPermanent Oracle.Filter.Singular
      pair = Grammar.before "choose " (Grammar.both (Grammar.after one " and ") (Grammar.after one ". "))
      titles s slot = do
        t <- foldMap pure (Map.lookup slot (Scope.slots s))
        f <- foldMap Noun.conjuncts (TargetSlot.filter t)
        (whose, _) <- filter ((/= Text.empty) . fst) (Grammar.render (Noun.qualifiers Noun.Permanent Oracle.Filter.Singular) s [f])
        fmap (<> whose) [Text.pack "the creature", Text.pack "the chosen creature"]
      named s (a, b) after = after {Scope.worded = fmap (\slot -> (titles s slot, slot)) [a, b], Scope.antecedent = [], Scope.called = []}
   in Grammar.mentioning " and target creature " $
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens pair,
            Grammar.parse = \s t -> do
              (slots, after, rest) <- Grammar.parse pair s t
              Grammar.parse g (named after slots after) rest,
            Grammar.render = \s a -> do
              [x, y] <- [Map.keys (Scope.slots s)]
              slots <- [(x, y), (y, x)]
              (t1, s1) <- Grammar.render pair s slots
              (t2, s2) <- Grammar.render g (named s slots s1) a
              pure (t1 <> t2, s2)
          }

choosingOne :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
choosingOne g =
  let -- What was exiled is "that card" as what has just been is.
      stowed = Reference.noting (\slot s -> s {Scope.exiled = Just (slot, False)}) (Reference.targetCardExiled Oracle.Filter.Singular)
      -- "Choose target opponent", after which "they" are.
      opposed = Reference.targetPlayer
      -- "The creature", "the chosen creature" or "the chosen spell": what words better
      -- than these name, so that they are written only of a text wanted.
      titled words_ g_ =
        let said s = Foldable.null (Scope.called s) || Scope.called s == [Text.pack "spell"]
            named slot s = if said s then s {Scope.worded = (fmap Text.pack words_, slot) : Scope.worded s} else s
            asked s = Foldable.any (\t -> Foldable.any (\w -> Foldable.any (\end -> Text.isInfixOf (Text.pack (w <> end)) t) [" ", "."]) words_) (Scope.wanted s)
         in g_ {Grammar.parse = \s t -> fmap (\(slot, after, rest) -> (slot, named slot after, rest)) (Grammar.parse g_ s t), Grammar.render = \s slot -> fmap (fmap (\after -> if asked s then named slot after else after)) (Grammar.render g_ s slot)}
      chosenBefore joints = Grammar.before "choose " (Grammar.choice (fmap (Grammar.after (Grammar.choice [stowed, opposed, titled ["the creature", "the chosen creature"] (Reference.targetPermanent Oracle.Filter.Singular), titled ["the chosen spell"] Reference.targetSpell, Reference.targetPermanentOrSuspended, Reference.targetPermanent Oracle.Filter.Plural, Reference.targetCardFrom PlayerRelation.You Nothing " in your graveyard" Oracle.Filter.Singular, Reference.targetCardFrom PlayerRelation.You Nothing " in your graveyard" Oracle.Filter.Plural, Doing.exiledTarget Oracle.Filter.Singular])) joints))
      target = chosenBefore [". ", ", then "]
      worked n = case n of
        SlotCount.Computed _ -> True
        _ -> False
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens target,
          Grammar.parse = \s t -> do
            (_, after, rest) <- Grammar.parse target s t
            Grammar.parse g after rest,
          Grammar.render = \s a -> do
            -- A number worked out may be said apart from what is done with them, and
            -- overload says "chosen" of what is.
            Monad.guard (Foldable.any (worked . TargetSlot.count) (Scope.slots s) || Maybe.isJust (Scope.wanted s) || Scope.overloaded s || rolling a || not (Foldable.any (Map.null . Scope.slots . snd) (Grammar.render g s a)))
            slot <- Map.keys (Scope.slots s)
            -- A roll is a sentence of its own only of a text wanted, so that a
            -- table's wordings are not all written twice.
            (t1, s1) <- Grammar.render (chosenBefore [if rolling a && not (Foldable.any (Text.isInfixOf (Text.pack ". roll ")) (Scope.wanted s)) then ", then " else ". "]) s slot
            (t2, s2) <- Grammar.render g s1 a
            pure (t1 <> t2, s2)
        }
