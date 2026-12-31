{-# LANGUAGE Safe #-}

-- What triggers once something is done as an ability resolves (CR 603.12).
module Parun.Oracle.Syntax.Prompting where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Payment as Payment
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Spending as Spending
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.WhenSpent as WhenSpent
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | ". When you do, ...", whose words are a reflexive ability's (CR 603.12), of
-- the payload given.
whenDone :: String -> Grammar (Modal.Modal Card.Card Ability) -> Grammar Effect
whenDone literal modal = Grammar.embed Reflexive.arm Reflexive.payload (Grammar.before literal (separately modal))

-- | "Add {G}. When you spend this mana to cast a Dragon creature spell, you gain 2
-- life" (CR 106.6): what the mana, once spent, has trigger.
spent :: Grammar [Effect] -> Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
spent sentence modal =
  let watching (((spender, f), activated), duration) = WhenSpent.MkWhenSpent {WhenSpent.casts = f, WhenSpent.activations = activated, WhenSpent.spender = spender, WhenSpent.ability = Reflexive.spent, WhenSpent.duration = duration}
      watched w = (((WhenSpent.spender w, WhenSpent.casts w), WhenSpent.activations w), WhenSpent.duration w)
      make (es, (w, m)) = case es of
        [Effect.AddMana a] | Maybe.isNothing (ManaAddition.whenSpent a) -> Just (Sentence.clause Optionality.Mandatory Nothing (Reflexive.spending a {ManaAddition.whenSpent = Just (watching w)} m))
        _ -> Nothing
      match c = case Sentence.effects c of
        [_, Effect.AddMana a] | Just w <- ManaAddition.whenSpent a, Just m <- Reflexive.unspent (Sentence.effects c) -> Just ([Effect.AddMana a {ManaAddition.whenSpent = Nothing}], (watched w, m))
        _ -> Nothing
      spenders = Grammar.choice [Grammar.exactly "you spend this mana to cast " PlayerRelation.You, Grammar.exactly "that mana is spent to cast " PlayerRelation.AnyPlayer]
      lasting = Grammar.choice [Grammar.exactly "" Nothing, Grammar.exactly " this turn" (Just Duration.UntilEndOfTurn)]
      named = Reference.noting (\_ s -> s {Scope.antecedent = [Trigger.castSpell], Scope.befallen = [Trigger.castSpell], Scope.called = [Text.pack "spell"], Scope.gathered = Nothing, Scope.plural = False})
      activating = Grammar.choice [Grammar.exactly "" False, Grammar.exactly " or activate an ability" True]
      -- "That spell or ability", whichever it was.
      either_ = Reference.noting (\((_, activated), _) s -> if activated then s {Scope.antecedent = [], Scope.befallen = [], Scope.called = [], Scope.joint = [Trigger.castSpell, Trigger.thatAbility]} else s)
      event = either_ . named $ Grammar.both (Grammar.both (Grammar.both spenders Spending.castable) activating) lasting
   in Grammar.mentioning " mana " . Grammar.whereSaid [". when you spend this mana ", ". when that mana is spent "] $
        Grammar.partial make (\c -> Monad.mfilter ((== Just c) . make) (match c)) (Grammar.both sentence (Grammar.before ". when " (Grammar.both event (Grammar.before ", " (separately modal)))))

-- | A payment that creates the ability.
reflexive :: Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
reflexive = Payment.whenPaid . Grammar.only . whenDone ". when you do, "

-- | "Sacrifice a creature. When you do, ...": there may be none to sacrifice.
compelled :: Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
compelled = Grammar.mentioning ". when you do, " . Payment.sacrificing . Grammar.only . whenDone ". when you do, "

-- | What must be done rather than may, which the ability asks of itself whether
-- it was. Tokens created instead of others would each be one it was done for,
-- and so would counters (Craig Boone, Novac Guard's ruling).
prompted :: Grammar [Effect] -> Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
prompted sentence modal =
  let counted e = case e of
        Effect.PutCounters _ -> True
        _ -> False
      creates e = case e of
        Effect.Create _ -> True
        Effect.CreateCopy _ -> True
        _ -> False
      sacrifices e = case e of
        Effect.PlayerSacrifices x -> PlayerSacrifices.players x == Reference.you
        _ -> False
      -- 'vanished' asks it of the card the source became.
      vanishes e = case e of
        Effect.MoveToZone m -> MoveToZone.ref m == ObjectRef.InSlot Target.becameSlot && MoveToZone.zone m == Zone.Exile
        _ -> False
   in Grammar.mentioning ". when you do, " . Grammar.choice . (: [placing sentence modal]) $
        Grammar.partial
          (\(es, a) -> Monad.guard (not (Foldable.any (\e -> creates e || counted e || vanishes e || sacrifices e || Sentence.isLater e || Sentence.enters e) es)) *> Just (Sentence.clause Optionality.Mandatory Nothing (es <> [a])))
          ( \c -> do
              Monad.guard (c == Sentence.clause Optionality.Mandatory Nothing (Sentence.effects c))
              (es, a) <- List.unsnoc (Sentence.effects c)
              Monad.guard (not (Foldable.null es) && not (Foldable.any (\e -> creates e || sacrifices e) es)) *> Just (es, a)
          )
          (Grammar.both sentence (whenDone ". when you do, " modal))

-- | "You may discard your hand and draw two cards. When you do, ...", of what no
-- cost is, a draw being none.
accepted :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
accepted optional modal =
  let draws e = case e of
        Effect.Draw _ -> True
        _ -> False
      with c es = c {Clause.effects = Seq.fromList es}
   in Grammar.mentioning ". when you do, " $
        Grammar.embed
          (\(c, a) -> with c (Sentence.effects c <> [a]))
          (\c -> do (es, a) <- List.unsnoc (Sentence.effects c); Monad.guard (Foldable.any draws es) *> Just (with c es, a))
          (Grammar.both (Grammar.admitting (const (Foldable.any draws . Sentence.effects)) optional) (whenDone ". when you do, " modal))

-- | "Put two +1/+1 counters on target creature. When you do, ...", as many times
-- over as that many were put there, by Craig Boone, Novac Guard's ruling.
placing :: Grammar [Effect] -> Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
placing sentence modal =
  let slot = SlotName.MkSlotName (Text.pack "placed")
      times n = if n == 1 then Quantity.InSlot slot else Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient {Quotient.rounding = Rounding.Down, Quotient.quantity = Quantity.InSlot slot, Quotient.divisor = Quantity.Literal n}))
      over n a = Effect.ForEachNumber ForEachNumber.MkForEachNumber {ForEachNumber.upTo = times n, ForEachNumber.slot = SlotName.MkSlotName (Text.pack "occurrence"), ForEachNumber.body = pure a, ForEachNumber.payGate = Nothing, ForEachNumber.individually = False}
      make (es, a) = case es of
        [Effect.PutCounters p]
          | Quantity.Literal n <- PutCounters.quantity p,
            n > 0,
            Maybe.isNothing (PutCounters.slot p),
            Foldable.null (PutCounters.also p) ->
              Just (Sentence.clause Optionality.Mandatory Nothing [Effect.PutCounters p {PutCounters.slot = Just slot}, over n a])
        _ -> Nothing
      match c = case Sentence.effects c of
        [Effect.PutCounters p, Effect.ForEachNumber f] | [a] <- Foldable.toList (ForEachNumber.body f) -> Just ([Effect.PutCounters p {PutCounters.slot = Nothing}], a)
        _ -> Nothing
   in Grammar.partial make (\c -> Monad.mfilter ((== Just c) . make) (match c)) (Grammar.both sentence (whenDone ". when you do, " modal))

-- | "Target player sacrifices a creature of their choice. When they do, ...", in
-- whose words "the sacrificed creature" is that one.
coerced :: Grammar [Effect] -> Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
coerced sentence modal =
  let literal = ". when they do, "
      holding slot x = Effect.PlayerSacrifices x {PlayerSacrifices.permanents = slot}
      took e = case e of
        Effect.PlayerSacrifices x | PlayerSacrifices.players x /= Reference.you && PlayerSacrifices.quantity x == Quantity.Literal 1 -> Just x
        _ -> Nothing
      taken = SlotName.MkSlotName (Text.pack "sacrificed")
      called x s = s {Scope.yielded = (Monad.guard (Foldable.elem (Filter.HasCardType CardType.Creature) (Noun.conjuncts (PlayerSacrifices.filter x))) *> [(Text.pack "the sacrificed creature", taken)]) <> Scope.yielded s}
      forced =
        Reference.noting (flip (Foldable.foldr (maybe id called . took))) $
          Grammar.partial
            (\es -> case es of [e] | Just x <- took e, Maybe.isNothing (PlayerSacrifices.permanents x) -> Just [holding (Just taken) x]; _ -> Nothing)
            (\es -> case es of [e] | Just x <- took e, PlayerSacrifices.permanents x == Just taken -> Just [holding Nothing x]; _ -> Nothing)
            sentence
   in Grammar.mentioning literal $
        Grammar.embed
          (\(es, a) -> Sentence.clause Optionality.Mandatory Nothing (es <> [a]))
          (List.unsnoc . Sentence.effects)
          (Grammar.both forced (whenDone literal modal))

-- | "It connives. When it connives this way, ...", which it does whatever
-- it could not do of that (CR 701.50f).
connived :: Grammar [Effect] -> Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
connived sentence modal =
  let connives e = case e of
        Effect.Connive _ -> True
        _ -> False
      literal = ". when it connives this way, "
   in Grammar.mentioning literal $
        Grammar.embed
          (\(es, a) -> Sentence.clause Optionality.Mandatory Nothing (es <> [a]))
          (Monad.mfilter (Foldable.all connives . fst) . List.unsnoc . Sentence.effects)
          (Grammar.both (Grammar.admitting (const (Foldable.all connives)) sentence) (whenDone literal modal))

-- | "You may exile ~. When you do, ...", or "exile it" where that is no choice,
-- asked of whether it was exiled.
vanished :: Grammar (Modal.Modal Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
vanished modal =
  let -- The card the source became, which its name is once it has left.
      became = Grammar.admitting (\st _ -> Scope.departed st == Just Target.selfSlot) (Grammar.exactly Reference.self Target.becameSlot)
      gone which = Grammar.both (Reference.inSlot (Grammar.choice which)) (whenDone ". when you do, " modal)
      did = Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.Type.OverBound BoundReading.AsBound Move.goneSlot) (Filter.And []) Aggregation.Members))
   in Grammar.mentioning ". when you do, " $
        Grammar.embed
          (\(way, (r, a)) -> [Sentence.clause way Nothing (Move.departing r), (Sentence.clause Optionality.Mandatory Nothing [a]) {Clause.condition = Just did}])
          (\cs -> case cs of [c, b] | [Effect.MoveToZone m] <- Sentence.effects c, [a] <- Sentence.effects b -> Just (Clause.optionality c, (MoveToZone.ref m, a)); _ -> Nothing)
          ( Grammar.choice
              [ Grammar.both (Grammar.exactly "you may exile " Sentence.may) (gone [became, Reference.pronoun "it", Grammar.admitting (\st _ -> Maybe.isNothing (Scope.departed st)) Reference.source]),
                Grammar.both (Grammar.exactly "exile " Optionality.Mandatory) (gone [became, Grammar.admitting (\_ slot -> slot == Target.becameSlot) (Reference.pronoun "it")])
              ]
          )

-- | "You may forage. When you do, ...": an instruction, unlike what is paid (CR
-- 701.61a).
foraged :: Natural.Natural -> Grammar (Modal.Modal Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
foraged place modal =
  let make a = [Sentence.clause Sentence.may Nothing [Effect.Forage], Sentence.clause Optionality.Mandatory (Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex place :| []))) [a]]
   in Grammar.embed make (\cs -> case cs of [_, c] | [a] <- Sentence.effects c -> Just a; _ -> Nothing) (Grammar.before "you may forage" (whenDone ". when you do, " modal))

-- | Another ability's words, whose target slots are its own.
separately :: Grammar a -> Grammar a
separately whole =
  let kept s after = after {Scope.slots = Scope.slots s}
      -- What was paid is known by the time it triggers.
      g = Reference.supposing (\s -> s {Scope.known = if Scope.known s == Scope.Paid then Scope.Announced else Scope.known s}) whole
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, kept s after, rest)) (Grammar.parse g s t),
          Grammar.render = \s a -> fmap (fmap (kept s)) (Grammar.render g s a)
        }
