{-# LANGUAGE Safe #-}

-- Damage dealt by an instruction (CR 120), and what is said of having been dealt
-- it.
module Parun.Oracle.Syntax.Dealing where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Replacement as Replacement
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ExcessDestination as ExcessDestination
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | Damage whose recipients are named for a later instruction's "dealt damage
-- this way" to mean. No name where no instruction does, and no reading where no
-- damage was dealt before one.
harming :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
harming =
  let named slot e = case e of
        Effect.DealDamage d -> Effect.DealDamage d {DealDamage.damaged = slot}
        _ -> e
      bound f = Foldable.elem (Filter.IsBound Replacement.damagedSlot) (Noun.conjuncts f)
      mentions e = case e of
        Effect.Replace r | ReplacementEffect.ZoneChangeR z <- Replace.effect r -> bound (ZoneChangePattern.whatObject (ZoneChangeR.matching z))
        Effect.ArmDelayedTrigger _ | Just ((_, TriggerCondition.Leaves t), _, _) <- Reflexive.deferred e, LeavingPermanent.Matching f <- LeavesTrigger.permanent t -> bound f
        _ -> Foldable.any (\(r, _) -> case r of ObjectRef.EachMatching f -> bound f; _ -> False) (affecting e)
      asked c = case c of
        Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> bound (Count.Type.filter n) || c == playerHarmed
        _ -> False
      deals e = case e of
        Effect.DealDamage _ -> True
        _ -> False
      -- Whether each condition and effect, in order, asks for the name or could
      -- take it.
      steps c = foldMap (\x -> [(asked x, False)]) (Clause.condition c) <> fmap (\e -> (mentions e, deals e)) (Foldable.toList (Clause.effects c))
      make cs =
        let (before, after) = break fst (Foldable.concatMap steps cs)
         in case (after, fmap fst (filter (snd . snd) (zip [0 :: Int ..] before))) of
              ([], _) -> Just cs
              (_, dealings) -> fmap (\at -> snd (Traversable.mapAccumL (place at) 0 cs)) (Maybe.listToMaybe (reverse dealings))
      place at n c =
        let (end, es) = Traversable.mapAccumL (\k e -> (k + 1, if k == at then named (Just Replacement.damagedSlot) e else e)) (n + Foldable.length (Clause.condition c)) (Foldable.toList (Clause.effects c))
         in (end, c {Clause.effects = Seq.fromList es})
      nameless :: [Clause.Clause Card.Card Ability] -> [Clause.Clause Card.Card Ability]
      nameless = fmap (\c -> c {Clause.effects = fmap (named Nothing) (Clause.effects c)})
   in Grammar.partial make (\cs -> Monad.guard (make (nameless cs) == Just cs) *> Just (nameless cs))

-- | No reading where "when damage is prevented this way" is watched for and no
-- instruction before it prevents any.
shielding :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
shielding =
  let prevents e = case e of
        Effect.PreventAllDamage _ -> True
        Effect.PreventNextDamage _ -> True
        Effect.NextDamageInstance _ -> True
        _ -> False
      watches e = case Reflexive.deferred e of
        Just ((_, TriggerCondition.SelfPreventsDamage _), _, _) -> True
        _ -> False
      sheltered es = not (Foldable.any watches (takeWhile (not . prevents) es))
   in Grammar.admitting (const (sheltered . Foldable.concatMap (Foldable.toList . Clause.effects)))

-- | What an instruction of these kinds does its work on, and the same done to
-- something else.
affecting :: Effect -> Maybe (ObjectRef.ObjectRef, ObjectRef.ObjectRef -> Effect)
affecting e = case e of
  Effect.Destroy d -> Just (Destroy.ref d, \r -> Effect.Destroy d {Destroy.ref = r})
  Effect.ModifyTarget m -> Just (ModifyTarget.ref m, \r -> Effect.ModifyTarget m {ModifyTarget.ref = r})
  Effect.Prohibit p | RestrictedCreatures.Named x <- Prohibit.affected p -> Just (x, \r -> Effect.Prohibit p {Prohibit.affected = RestrictedCreatures.Named r})
  Effect.Tap t -> Just (Tap.ref t, \r -> Effect.Tap t {Tap.ref = r})
  _ -> Nothing

-- | "A creature dealt damage this way can't be regenerated this turn" (CR
-- 701.19c).
shieldless :: Grammar Effect
shieldless =
  let every = ObjectRef.EachMatching (Filter.And [Filter.IsBound Replacement.damagedSlot, Filter.HasCardType CardType.Creature])
      barred = Effect.Prohibit Prohibit.MkProhibit {Prohibit.what = Prohibition.Regenerate, Prohibit.duration = Duration.UntilEndOfTurn, Prohibit.affected = RestrictedCreatures.Named every}
   in Grammar.choice (fmap (\literal -> Grammar.exactly (literal <> " dealt damage this way can't be regenerated this turn") barred) ["a creature", "creatures"])

-- | "A Dinosaur is dealt damage this way", "a player is dealt damage this way".
harmed :: Grammar Condition.Type.Condition
harmed =
  let count f = Comparing.compares (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Noun.conjunction (Filter.IsBound Replacement.damagedSlot : Noun.conjuncts f)))) Comparison.AtLeast 1
      match c = case c of
        Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And (_ : fs) <- Count.Type.filter n -> Just (Noun.conjunction fs)
        _ -> Nothing
      -- "It" would be one of them.
      unnamed s = s {Scope.antecedent = filter (== Target.selfSlot) (Scope.antecedent s), Scope.gathered = Nothing}
   in Reference.noting (const unnamed) (Grammar.choice [Grammar.exactly "a player is dealt damage this way" playerHarmed, Grammar.embed count match (Grammar.after (Syntax.Cost.articled Noun.Permanent) " is dealt damage this way")])

playerHarmed :: Condition.Type.Condition
playerHarmed = Comparing.compares (Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverPlayers (PlayerRef.EachInSlot Replacement.damagedSlot), Count.Type.filter = Filter.And [], Count.Type.aggregation = Aggregation.Members}) Comparison.AtLeast 1

-- | "~ deals 2 damage to any target", "it deals 1 damage to each creature and
-- each player", "target creature you control deals damage equal to its power to
-- another target creature" (CR 120).
damage :: Mood.Mood -> Grammar Effect
damage mood =
  let verb = if mood == Mood.Had then " deal " else " deals "
      -- A source of a name in the plural.
      together = Scope.rarely (dealing (Grammar.after named " deal "))
      -- "It" stays what it was: "~ deals 2 damage to it".
      named = Reference.noting (\_ s -> s {Scope.spoken = True}) (Grammar.exactly Reference.self Target.selfSlot)
      it = Grammar.choice [Grammar.admitting (\s _ -> Scope.spoken s) (Grammar.exactly "it" Target.selfSlot), Grammar.admitting (\s _ -> not (Scope.spoken s)) (Reference.lastKnown (Reference.pronoun "it"))]
      dealers = Grammar.choice [Reference.again named it, Reference.granting, Reference.lastKnown Reference.that, Reference.banished False ["that card"], Reference.targetPermanent Oracle.Filter.Singular]
      -- What the source is attached to, which the damage names by a slot of its own.
      hosted = Reference.noting (\_ s -> s {Scope.antecedent = [Reference.hostDealer], Scope.housed = False}) (Grammar.partial (const (Just Reference.hostDealer)) (\slot -> Monad.guard (slot == Reference.hostDealer) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.choice [Reference.hosting, Reference.tenant (ObjectRef.EachMatching Filter.IsHostOfSource)]))
   in Grammar.choice ([dealing (Grammar.after dealers verb), Reference.noting (const Reference.lodging) (rehoused (dealing (Grammar.after hosted verb)))] <> (Monad.guard (mood /= Mood.Had) *> [together]))

-- | "It deals 1 damage to its owner", whose owner card data asks of the source's
-- host.
rehoused :: Grammar Effect -> Grammar Effect
rehoused =
  let across from to e = case e of
        Effect.DealDamage d -> Effect.DealDamage d {DealDamage.parts = fmap (\p -> p {DamagePart.ref = moved from to (DamagePart.ref p)}) (DealDamage.parts d)}
        _ -> e
      moved from to r = case r of
        ObjectRef.Players who | PlayerRef.HolderOfBound role hop slot <- PlayersWho.players who, (hop, slot) == from -> ObjectRef.Players who {PlayersWho.players = uncurry (PlayerRef.HolderOfBound role) to}
        _ -> r
      own = (Hop.Itself, Reference.hostDealer)
      source = (Hop.Host, Target.selfSlot)
   in Grammar.embed (across own source) (Just . across source own)

-- | "One or two target creatures you control each deal damage equal to their
-- power to target creature an opponent controls".
severally :: Grammar Effect
severally =
  let make (slot, ref) = Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart ref (Count.against slot (Quantity.Measure Measure.Power))), DealDamage.dealer = Just slot, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False, DealDamage.psychic = False}
      match e = case e of
        Effect.DealDamage d | Just slot <- DealDamage.dealer d, [p] <- Foldable.toList (DealDamage.parts d) -> Just (slot, DamagePart.ref p)
        _ -> Nothing
   in Grammar.embed make match (Grammar.both (Grammar.after (Grammar.choice [Reference.pronouns "they", Reference.targetPermanent Oracle.Filter.Plural]) " each deal damage equal to their power to ") Reference.damaged)

-- | "Each creature you control deals damage equal to its power to that creature",
-- whom the words before those creatures name.
massed :: Grammar Effect
massed =
  let dealer = SlotName.MkSlotName (Text.pack "dealer")
      make (dealers, ref) = Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart ref (Count.against dealer (Quantity.Measure Measure.Power))), DealDamage.dealer = Just dealer, DealDamage.dealers = Just dealers, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False, DealDamage.psychic = False}
      match e = case e of
        Effect.DealDamage d | Just dealers <- DealDamage.dealers d, [p] <- Foldable.toList (DealDamage.parts d) -> Just (dealers, DamagePart.ref p)
        _ -> Nothing
      verb = " deals damage equal to its power to "
   in Grammar.mentioning verb (Grammar.embed make match (Grammar.both (Grammar.after (Reference.every "each " Oracle.Filter.Singular) verb) Reference.damaged))

-- | "Each of those creatures deals damage equal to its toughness to the other", of
-- two targets chosen together.
mutual :: Grammar Effect
mutual =
  let dealer = SlotName.MkSlotName (Text.pack "dealer")
      amount m slot = Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverBound BoundReading.AsBound slot, Count.Type.filter = Filter.IsBound dealer, Count.Type.aggregation = Aggregation.Total (Quantity.Measure m)}
      make a b m = Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.fromList [DamagePart.MkDamagePart (ObjectRef.InSlot b) (amount m a), DamagePart.MkDamagePart (ObjectRef.InSlot a) (amount m b)], DealDamage.dealer = Just dealer, DealDamage.dealers = Just (ObjectRef.AllOf (ObjectRef.InSlot a :| [ObjectRef.InSlot b])), DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False, DealDamage.psychic = False}
      both_ s = case fmap snd (Scope.worded s) of
        [a, b] -> Grammar.choice (fmap (\(w, m) -> Grammar.exactly ("each of those creatures deals damage equal to its " <> w <> " to the other") (make a b m)) [("power", Measure.Power), ("toughness", Measure.Toughness)])
        _ -> Grammar.choice []
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["each of those creatures "], Grammar.parse = \s t -> Grammar.parse (both_ s) s t, Grammar.render = \s e -> Grammar.render (both_ s) s e}

-- | Damage by whom the words before it name.
dealing :: Grammar SlotName.SlotName -> Grammar Effect
dealing dealers =
  let make dealer (parts, unpreventable) =
        Effect.DealDamage
          DealDamage.MkDealDamage
            { DealDamage.parts = Seq.fromList (fmap (\(n, r) -> DamagePart.MkDamagePart r n) parts),
              DealDamage.dealer = if dealer == Target.selfSlot then Nothing else Just dealer,
              DealDamage.dealers = Monad.guard (dealer == Reference.hostDealer) *> Just (ObjectRef.HostOfBound (HostOfBound.MkHostOfBound Target.selfSlot Nothing True)),
              DealDamage.excess = Nothing,
              DealDamage.tally = Nothing,
              DealDamage.damaged = Nothing,
              DealDamage.excessTally = Nothing,
              DealDamage.unpreventable = unpreventable,
              DealDamage.psychic = False
            }
      match e = case e of
        Effect.DealDamage d | not (DealDamage.psychic d) -> Just (fmap (\p -> (DamagePart.quantity p, DamagePart.ref p)) (Foldable.toList (DealDamage.parts d)), DealDamage.unpreventable d)
        _ -> Nothing
      -- CR 615.12.
      after_ = Grammar.choice [Grammar.exactly "" False, Grammar.exactly ". the damage can't be prevented" True, Grammar.exactly " and the damage can't be prevented" True]
      told e = case e of
        Effect.DealDamage d -> [Maybe.fromMaybe Target.selfSlot (DealDamage.dealer d)]
        _ -> []
   in summing . excessive $ Grammar.depending dealers told (\dealer -> Grammar.embed (make dealer) match (Grammar.both (dealt dealer) after_))

-- | "Excess damage is dealt to that creature's controller instead" (CR 120.4a),
-- said of the damage last in a sentence, after what its X is.
redirecting :: Grammar [Effect] -> Grammar [Effect]
redirecting g =
  let final = ". excess damage is dealt to that creature's controller instead"
      set to d = Effect.DealDamage d {DealDamage.excess = to}
      dealt_ es = case List.unsnoc es of
        Just (before_, Effect.DealDamage d) -> Just (before_, d)
        _ -> Nothing
      make (es, ()) = do
        (before_, d) <- dealt_ es
        Monad.guard (Maybe.isNothing (DealDamage.excess d)) *> Just (before_ <> [set (Just ExcessDestination.ToRecipientController) d])
      match es = do
        (before_, d) <- dealt_ es
        Monad.guard (DealDamage.excess d == Just ExcessDestination.ToRecipientController) *> Just (before_ <> [set Nothing d], ())
   in Grammar.choice [g, Grammar.mentioning final (Grammar.partial make match (Grammar.both g (Grammar.word final)))]

-- | Damage whose excess later words may ask for (CR 120.10).
excessive :: Grammar Effect -> Grammar Effect
excessive =
  let get e = case e of
        Effect.DealDamage d -> DealDamage.excessTally d
        _ -> Nothing
      set slot e = case e of
        Effect.DealDamage d -> Effect.DealDamage d {DealDamage.excessTally = slot}
        _ -> e
   in Reference.foretold ["excess damage"] "excess" get set (\slot _ s -> s {Scope.excess = Just slot})

-- | Damage whose amount later words may ask for: "you gain life equal to the
-- damage dealt this way".
summing :: Grammar Effect -> Grammar Effect
summing =
  let get e = case e of
        Effect.DealDamage d -> DealDamage.tally d
        _ -> Nothing
      set slot e = case e of
        Effect.DealDamage d -> Effect.DealDamage d {DealDamage.tally = slot}
        _ -> e
   in Reference.foretold [" damage dealt this way"] "dealt" get set (\slot _ -> Scope.tallying False ("damage dealt", "") (Quantity.InSlot slot))

-- | "Excess damage was dealt this way" (CR 120.10).
exceeded :: Grammar Condition.Type.Condition
exceeded =
  let whom = Grammar.choice (Grammar.word "" : fmap (Scope.rarely . Grammar.word) [" to that creature", " to that permanent", " to a permanent"])
      fought = Scope.rarely (Grammar.word "the creature the opponent controls is dealt excess damage this way")
      targeted s = Foldable.any (\slot -> Scope.creature s == Just slot) (Foldable.find (/= Target.selfSlot) (Scope.antecedent s))
      -- "Any target" need be no creature (CR 115.4).
      creature s = do
        slot <- Foldable.toList (Foldable.find (/= Target.selfSlot) (Scope.antecedent s))
        Monad.guard (Scope.creature s /= Just slot)
        pure (Comparing.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Filter.And [Filter.IsBound slot, Filter.HasCardType CardType.Creature]))))
   in Grammar.choice
        [ exceeding (Grammar.choice [Grammar.before "excess damage was dealt" (Grammar.after whom " this way"), fought]),
          -- Of a target that is one.
          exceedingWith (\s some -> Monad.guard (targeted s) *> [some]) (Scope.rarely (Grammar.word "excess damage was dealt to a creature this way")),
          exceedingWith (\s some -> fmap (\c -> Condition.Type.All [some, c]) (creature s)) (Grammar.word "excess damage was dealt to a creature this way")
        ]

-- | "It deals excess damage this way", after "when" (CR 603.12).
overdealt :: Grammar Condition.Type.Condition
overdealt = exceeding (Grammar.choice [Grammar.word "excess damage is dealt to the creature an opponent controls this way", Grammar.admitting (\s _ -> Scope.spoken s) (Grammar.word "it deals excess damage this way")])

-- | Words for there having been some, which "that much" is then.
exceeding :: Grammar () -> Grammar Condition.Type.Condition
exceeding = exceedingWith (const pure)

-- | 'exceeding', given what more the words ask.
exceedingWith :: (Scope.Scope -> Condition.Type.Condition -> [Condition.Type.Condition]) -> Grammar () -> Grammar Condition.Type.Condition
exceedingWith more g =
  let some slot = Comparing.compares (Quantity.InSlot slot) Comparison.AtLeast 1
      told slot after = Reference.reading slot after {Scope.much = Just (Quantity.InSlot slot)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            slot <- foldMap pure (Scope.excess s)
            c <- foldMap pure (more s (some slot))
            fmap (\((), after, rest) -> (c, told slot after, rest)) (Grammar.parse g s t),
          Grammar.render = \s c -> do
            slot <- foldMap pure (Scope.excess s)
            Monad.guard (Foldable.elem c (more s (some slot)))
            fmap (fmap (told slot)) (Grammar.render g s ())
        }

-- | What a dealer deals: so much to each of so many.
dealt :: SlotName.SlotName -> Grammar [(Quantity.Quantity, ObjectRef.ObjectRef)]
dealt dealer =
  let -- The same amount to each.
      shared :: Grammar (Quantity.Quantity, [ObjectRef.ObjectRef]) -> Grammar [(Quantity.Quantity, ObjectRef.ObjectRef)]
      shared =
        Grammar.partial
          (\(n, refs) -> Just (fmap ((,) n) refs))
          (\parts -> case parts of (n, _) : _ | Foldable.all ((== n) . fst) parts -> Just (n, fmap snd parts); _ -> Nothing)
      flipped :: Grammar (b, a) -> Grammar (a, b)
      flipped = Grammar.partial (\(a, b) -> Just (b, a)) (\(b, a) -> Just (a, b))
      one :: Grammar a -> Grammar [a]
      one = Grammar.partial (Just . pure) (\as -> case as of [a] -> Just a; _ -> Nothing)
      -- "It" is not the one dealing, which "itself" is, but the source before
      -- it: "~ deals 3 damage to target creature. That creature deals damage
      -- equal to its power to it".
      damaged = Grammar.choice [Grammar.admitting (\_ r -> dealer == Target.selfSlot || r /= ObjectRef.InSlot dealer) Reference.damaged, Grammar.exactly "itself" (ObjectRef.InSlot dealer), returned]
      returned = Grammar.admitting (\s _ -> dealer /= Target.selfSlot && Scope.spoken s && take 1 (Scope.antecedent s) == [dealer]) (Grammar.exactly "it" (ObjectRef.InSlot Target.selfSlot))
      recipients = Grammar.choice [Grammar.admitting (const (not . overlapping)) alongside, Reference.laxly alongside]
      alongside = Grammar.separated (Grammar.word " and ") damaged
      -- What is of both descriptions is dealt damage once ('Reference.eachOf').
      overlapping refs = Foldable.length (filter (\r -> case r of ObjectRef.EachMatching _ -> True; _ -> False) refs) > 1
      part = Grammar.choice [Grammar.both (Grammar.after Number.measured " damage to ") damaged, half]
      half = Grammar.both (Grammar.after (Count.halfX "damage") ", to ") damaged
      twofold = Grammar.partial (\(a, b) -> Just [a, b]) (\as -> case as of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both part (Grammar.choice [Grammar.before " and " part, Scope.rarely (Grammar.before ", and " part)]))
      -- Whichever of the two the event says was dealt damage.
      either_ = Grammar.admitting (\s _ -> Foldable.null (Scope.targeted s) && Scope.person s == Just Trigger.thatPlayer && Scope.befallen s == [Trigger.combatDamager]) (Grammar.exactly "that permanent or player" (fmap ObjectRef.InSlot [Target.becameSlot, Trigger.thatPlayer]))
      -- "Its power" is the dealer's.
      equal = Grammar.before "equal to " (Reference.speakingOf dealer Count.amount)
      computed :: Grammar (Quantity.Quantity, a) -> Grammar (Quantity.Quantity, a)
      computed = Grammar.admitting (const (\(q, _) -> case q of Quantity.Literal _ -> False; Quantity.InSlot slot -> slot /= Target.xSlot; _ -> True))
      shares = Grammar.choice [Number.thatMuch "that much", Number.amount]
      divided =
        Grammar.depending
          (Grammar.after shares " damage divided as you choose among ")
          (const [])
          (one . Grammar.partial (\slot -> Just (Quantity.Share slot, ObjectRef.InSlot slot)) (const Nothing) . Reference.targetDivided)
      -- Rendered apart, since the total is on the slot.
      dividing =
        divided
          { Grammar.render = \s parts -> case parts of
              [(Quantity.Share a, ObjectRef.InSlot b)]
                | a == b -> do
                    total <- foldMap (foldMap pure . TargetSlot.divided) (Map.lookup a (Scope.slots s))
                    (t1, s1) <- Grammar.render (Grammar.after shares " damage divided as you choose among ") s total
                    (t2, s2) <- Grammar.render (Reference.targetDivided total) s1 a
                    pure (t1 <> t2, s2)
              _ -> []
          }
   in Grammar.choice
        [ shared (Grammar.both (Grammar.after Number.measured " damage to ") (Grammar.choice [recipients, Reference.theirs])),
          shared (Grammar.both (Grammar.after Number.measured " damage to each of ") (Grammar.admitting (const ((> 2) . Foldable.length)) (Grammar.listed "and/or" damaged))),
          shared (computed (Grammar.both (Grammar.before "damage " (Grammar.after equal " to ")) (Grammar.admitting (const ((> 1) . Foldable.length)) recipients))),
          twofold,
          shared (Grammar.both (Grammar.after Number.measured " damage to ") either_),
          one (computed (flipped (Grammar.both (Grammar.before "damage to " (Grammar.after damaged " ")) equal))),
          one (computed (Grammar.both (Grammar.before "damage " (Grammar.after equal " to ")) damaged)),
          one (Count.perEach part),
          dividing
        ]
