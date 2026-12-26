{-# LANGUAGE Safe #-}

-- Instructions (CR 608.2c) as sentences: "Destroy target creature", "you gain 3
-- life", "target creature gets +2/+2 and gains trample until end of turn".
module Parun.Oracle.Syntax.Effect where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Predefined as Predefined
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Doubling as Doubling
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Library as Library
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Prevention as Prevention
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Replacement as Replacement
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Syntax.Token as Token
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Discover as Discover
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.InitiativeTarget as InitiativeTarget
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaAmong as ManaAmong
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManifestDread as ManifestDread
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Times as Times
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.UntapScope as UntapScope
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZoneScope as ZoneScope

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | An ability in quotation marks, which an instruction or a static ability gives.
quotation :: Grammar [Modification.Modification Ability]
quotation = Quotation.quotation activated modal

-- | A static ability's sentence, without its period.
statics :: Grammar Static.Statics
statics = Static.statics quotation

-- | How an instruction is put.
data Mood
  = -- | On its own: "you gain 3 life", "target creature gets +1/+1".
    Stated
  | -- | After "you may": "gain 3 life".
    Offered
  | -- | After "you may have": "target creature get +1/+1".
    Had
  deriving (Bounded, Enum, Eq, Show)

-- | One instruction or more said in one breath.
instruction :: Mood -> Grammar [Effect]
instruction mood =
  let commands = [Grammar.only (Grammar.choice [Doubling.doubling, Doubling.exchange, exiling move, status, stack, special, counters, uncounting, Pile.look, Library.returned]), untapping, mana, repeated, Prevention.prevention rider]
      statements = [Grammar.only (Doubling.totalling (mood == Had)), Grammar.only (damage mood), Grammar.only (acts mood), Grammar.only (if mood == Had then Grammar.choice [] else Library.owners), change mood, players mood]
   in -- A pile's words come first below, a card in a library not being returned.
      Grammar.distinct . Reference.wanting . Reference.noting (\es s -> s {Scope.trailing = Foldable.all modifying es}) . Grammar.choice $ case mood of
        Stated -> Grammar.only (Replacement.lasting instructing) : Grammar.only (Grammar.choice [unprevented, shieldless, prohibited, harmless, unblockable, elided, Grammar.exactly "the Ring tempts you" Effect.TemptWithTheRing, vote, severally, Doubling.mutual, Pile.turned, Pile.permitted, Grammar.before "you may " Pile.casting]) : struck : fmap Pile.instruction [Pile.Told, Pile.Allowed] <> statements <> commands
        Offered -> Pile.instruction Pile.Offered : Grammar.only Pile.turned : commands <> [performed Second Reference.you]
        Had -> statements

-- | How instructions are said in place of an event.
instructing :: Replacement.Saying
instructing = Replacement.MkSaying {Replacement.instruction = instruction Stated, Replacement.rider = rider}

-- | What else happens as damage is prevented (CR 615.5), of "the damage
-- prevented this way": what prevents it is said first.
rider :: Grammar (RiderObligation.RiderObligation, [Effect])
rider =
  let prevented = Quantity.InSlot Target.thatMuchSlot
      stated = Replacement.obliged . Grammar.before ". "
      life :: Grammar [Effect]
      life = Grammar.exactly "you gain life equal to the damage prevented this way" [Effect.GainLife (PlayerQuantity.MkPlayerQuantity Reference.you prevented)]
      -- "For each 1 damage prevented this way, create a token".
      each = Grammar.partial (traverse (scale prevented)) (traverse (unscale prevented)) (instruction Stated)
      way = "for each 1 damage prevented this way"
      dealt_ = Replacement.amounting Target.thatMuchSlot (instruction Stated)
      offered = Grammar.partial (Just . (,) RiderObligation.Optional) (\(obligation, es) -> Monad.guard (obligation == RiderObligation.Optional) *> Just es) (Grammar.before ". if damage is prevented this way, you may have " (Replacement.amounting Target.thatMuchSlot (instruction Had)))
   in Grammar.choice [stated life, stated (Grammar.before (way <> ", ") each), stated (Grammar.after each (" " <> way)), stated (Grammar.before "if damage is prevented this way, " dealt_), offered]

-- | "Damage can't be prevented this turn" (CR 615.12).
unprevented :: Grammar Effect
unprevented =
  Grammar.exactly
    "damage can't be prevented this turn"
    (Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilEndOfTurn, AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer), AffectPlayers.effect = PlayerEffect.DamageCantBePrevented (Prevention.matching Nothing (Filter.And []) (Nothing, Nothing))})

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

-- | What an instruction of these kinds does its work on, and the same done to
-- something else.
affecting :: Effect -> Maybe (ObjectRef.ObjectRef, ObjectRef.ObjectRef -> Effect)
affecting e = case e of
  Effect.Destroy d -> Just (Destroy.ref d, \r -> Effect.Destroy d {Destroy.ref = r})
  Effect.ModifyTarget m -> Just (ModifyTarget.ref m, \r -> Effect.ModifyTarget m {ModifyTarget.ref = r})
  Effect.Prohibit p | RestrictedCreatures.Named x <- Prohibit.affected p -> Just (x, \r -> Effect.Prohibit p {Prohibit.affected = RestrictedCreatures.Named r})
  Effect.Tap t -> Just (Tap.ref t, \r -> Effect.Tap t {Tap.ref = r})
  _ -> Nothing

-- | "If a creature is dealt damage this way, destroy it": to every one there is.
struck :: Grammar [Effect]
struck =
  let one = ObjectRef.InSlot Replacement.damagedSlot
      every f = ObjectRef.EachMatching (Noun.conjunction (Filter.IsBound Replacement.damagedSlot : Noun.conjuncts f))
      turned from to e = affecting e >>= \(r, with) -> Monad.guard (r == from) *> Just (with to)
      match es = do
        e <- Maybe.listToMaybe es
        (ObjectRef.EachMatching (Filter.And (Filter.IsBound slot : fs)), _) <- affecting e
        Monad.guard (slot == Replacement.damagedSlot && not (Foldable.null fs))
        let f = Noun.conjunction fs
        fmap ((,) f) (traverse (turned (every f) one) es)
      it g = Grammar.MkGrammar {Grammar.opens = Grammar.opens g, Grammar.parse = Grammar.parse g . spoken, Grammar.render = Grammar.render g . spoken}
      spoken s = s {Scope.antecedent = [Replacement.damagedSlot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}
   in Grammar.partial (\(f, es) -> traverse (turned one (every f)) es) match (Grammar.both (Grammar.before "if " (Grammar.after (Syntax.Cost.articled Noun.Permanent) " is dealt damage this way, ")) (it (instruction Stated)))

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
  let count f = Condition.compares (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Noun.conjunction (Filter.IsBound Replacement.damagedSlot : Noun.conjuncts f)))) Comparison.AtLeast 1
      match c = case c of
        Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And (_ : fs) <- Count.Type.filter n -> Just (Noun.conjunction fs)
        _ -> Nothing
      -- "It" would be one of them.
      unnamed s = s {Scope.antecedent = filter (== Target.selfSlot) (Scope.antecedent s), Scope.gathered = Nothing}
   in Reference.noting (const unnamed) (Grammar.choice [Grammar.exactly "a player is dealt damage this way" playerHarmed, Grammar.embed count match (Grammar.after (Syntax.Cost.articled Noun.Permanent) " is dealt damage this way")])

playerHarmed :: Condition.Type.Condition
playerHarmed = Condition.compares (Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverPlayers (PlayerRef.EachInSlot Replacement.damagedSlot), Count.Type.filter = Filter.And [], Count.Type.aggregation = Aggregation.Members}) Comparison.AtLeast 1

-- | Whether an effect is a change to what an object is.
modifying :: Effect -> Bool
modifying e = case e of
  Effect.ModifyTarget _ -> True
  _ -> False

-- | A separator after which a subject is said again.
apart :: String -> Grammar ()
apart = Reference.noting (\_ s -> s {Scope.trailing = False}) . Grammar.word

-- | What more is said of the object named last, itself left unsaid: "~ gets +2/+0
-- until end of turn and can't be blocked this turn".
elided :: Grammar Effect
elided =
  let -- Not the source, where creatures have been named since.
      slot = Grammar.admitting (\s _ -> Scope.trailing s && Foldable.null (Scope.gathered s)) (Grammar.choice [Reference.pronoun "", Reference.pronouns ""])
   in Grammar.choice [unblocked slot "can't be blocked", dealing (Grammar.after slot "deals ")]

-- | "~ deals 2 damage to any target", "it deals 1 damage to each creature and
-- each player", "target creature you control deals damage equal to its power to
-- another target creature" (CR 120).
damage :: Mood -> Grammar Effect
damage mood =
  let verb = if mood == Had then " deal " else " deals "
      -- "It" stays what it was: "~ deals 2 damage to it".
      named = Grammar.exactly Reference.self Target.selfSlot
      dealers = Grammar.choice [Reference.again named (Reference.lastKnown (Reference.pronoun "it")), Reference.granting, Reference.lastKnown Reference.that, Reference.targetPermanent Oracle.Filter.Singular]
   in dealing (Grammar.after dealers verb)

-- | "One or two target creatures you control each deal damage equal to their
-- power to target creature an opponent controls".
severally :: Grammar Effect
severally =
  let make (slot, ref) = Effect.DealDamage DealDamage.MkDealDamage {DealDamage.parts = Seq.singleton (DamagePart.MkDamagePart ref (Count.against slot (Quantity.Measure Measure.Power))), DealDamage.dealer = Just slot, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False}
      match e = case e of
        Effect.DealDamage d | Just slot <- DealDamage.dealer d, [p] <- Foldable.toList (DealDamage.parts d) -> Just (slot, DamagePart.ref p)
        _ -> Nothing
   in Grammar.embed make match (Grammar.both (Grammar.after (Grammar.choice [Reference.pronouns "they", Reference.targetPermanent Oracle.Filter.Plural]) " each deal damage equal to their power to ") Reference.damaged)

-- | Damage by whom the words before it name.
dealing :: Grammar SlotName.SlotName -> Grammar Effect
dealing dealers =
  let make dealer (parts, unpreventable) =
        Effect.DealDamage
          DealDamage.MkDealDamage
            { DealDamage.parts = Seq.fromList (fmap (\(n, r) -> DamagePart.MkDamagePart r n) parts),
              DealDamage.dealer = if dealer == Target.selfSlot then Nothing else Just dealer,
              DealDamage.dealers = Nothing,
              DealDamage.excess = Nothing,
              DealDamage.tally = Nothing,
              DealDamage.damaged = Nothing,
              DealDamage.excessTally = Nothing,
              DealDamage.unpreventable = unpreventable
            }
      match e = case e of
        Effect.DealDamage d -> Just (fmap (\p -> (DamagePart.quantity p, DamagePart.ref p)) (Foldable.toList (DealDamage.parts d)), DealDamage.unpreventable d)
        _ -> Nothing
      -- CR 615.12.
      prevented = Grammar.choice [Grammar.exactly "" False, Grammar.exactly ". the damage can't be prevented" True, Grammar.exactly " and the damage can't be prevented" True]
      told e = case e of
        Effect.DealDamage d -> [Maybe.fromMaybe Target.selfSlot (DealDamage.dealer d)]
        _ -> []
   in Grammar.depending dealers told (\dealer -> Grammar.embed (make dealer) match (Grammar.both (dealt dealer) prevented))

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
      damaged = Grammar.choice [Reference.damaged, Grammar.exactly "itself" (ObjectRef.InSlot dealer)]
      recipients = Grammar.choice [Grammar.admitting (const (not . overlapping)) alongside, Reference.laxly alongside]
      alongside = Grammar.separated (Grammar.word " and ") damaged
      -- What is of both descriptions is dealt damage once ('Reference.eachOf').
      overlapping refs = Foldable.length (filter (\r -> case r of ObjectRef.EachMatching _ -> True; _ -> False) refs) > 1
      part = Grammar.both (Grammar.after Number.measured " damage to ") damaged
      twofold = Grammar.partial (\(a, b) -> Just [a, b]) (\as -> case as of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both part (Grammar.before " and " part))
      -- "Its power" is the dealer's.
      equal = Grammar.before "equal to " (Reference.speakingOf dealer Count.amount)
      computed :: Grammar (Quantity.Quantity, a) -> Grammar (Quantity.Quantity, a)
      computed = Grammar.admitting (const (\(q, _) -> case q of Quantity.Literal _ -> False; Quantity.InSlot _ -> False; _ -> True))
      divided =
        Grammar.depending
          (Grammar.after Number.amount " damage divided as you choose among ")
          (const [])
          (one . Grammar.partial (\slot -> Just (Quantity.Share slot, ObjectRef.InSlot slot)) (const Nothing) . Reference.targetDivided)
      -- Rendered apart, since the total is on the slot.
      dividing =
        divided
          { Grammar.render = \s parts -> case parts of
              [(Quantity.Share a, ObjectRef.InSlot b)]
                | a == b -> do
                    total <- foldMap (foldMap pure . TargetSlot.divided) (Map.lookup a (Scope.slots s))
                    (t1, s1) <- Grammar.render (Grammar.after Number.amount " damage divided as you choose among ") s total
                    (t2, s2) <- Grammar.render (Reference.targetDivided total) s1 a
                    pure (t1 <> t2, s2)
              _ -> []
          }
   in Grammar.choice
        [ shared (Grammar.both (Grammar.after Number.measured " damage to ") (Grammar.choice [recipients, Reference.theirs])),
          shared (Grammar.both (Grammar.after Number.measured " damage to each of ") (Grammar.admitting (const ((> 2) . Foldable.length)) (Grammar.listed "and/or" damaged))),
          shared (computed (Grammar.both (Grammar.before "damage " (Grammar.after equal " to ")) (Grammar.admitting (const ((> 1) . Foldable.length)) recipients))),
          twofold,
          one (computed (flipped (Grammar.both (Grammar.before "damage to " (Grammar.after damaged " ")) equal))),
          one (computed (Grammar.both (Grammar.before "damage " (Grammar.after equal " to ")) damaged)),
          one (Count.perEach part),
          dividing
        ]

-- | A move of the object to the zone, from anywhere or from the origin given.
moving :: Zone.Zone -> Maybe Zone.Zone -> LibraryPlacement.LibraryPlacement -> ObjectRef.ObjectRef -> Effect
moving zone origin placement ref =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ref,
        MoveToZone.zone = zone,
        MoveToZone.riders = EntryRiders.defaultValue,
        MoveToZone.slot = Nothing,
        MoveToZone.origin = origin,
        MoveToZone.placement = placement,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }

-- | What moves an object to another zone or destroys it (CR 400.7, CR 701.8).
move :: Grammar Effect
move =
  let destroy how =
        Grammar.embed
          (\r -> Effect.Destroy Destroy.MkDestroy {Destroy.ref = r, Destroy.regenerability = how, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing})
          (\e -> case e of Effect.Destroy d -> Just (Destroy.ref d); _ -> Nothing)
      to zone origin placement =
        Grammar.embed
          (moving zone origin placement)
          (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing)
      put zone = to zone Nothing LibraryPlacement.defaultValue
      at position = to Zone.Library Nothing (LibraryPlacement.Stated position)
      sacrifice :: Sacrificer.Sacrificer -> Grammar ObjectRef.ObjectRef -> Grammar Effect
      sacrifice who =
        Grammar.embed
          (\r -> Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect r who Nothing Nothing))
          (\e -> case e of Effect.Sacrifice x -> Just (SacrificeEffect.ref x); _ -> Nothing)
      cards relation = fmap (Reference.inSlot . Reference.targetCard relation) [Oracle.Filter.Singular, Oracle.Filter.Plural]
      yours = Grammar.choice (cards PlayerRelation.You)
      anyones = Grammar.choice (Foldable.concatMap cards [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer])
      card = Grammar.choice (fmap (Reference.inSlot . Reference.targetCardFrom PlayerRelation.You Nothing "") [Oracle.Filter.Singular, Oracle.Filter.Plural])
      -- "Target creature card and target land card", moved as one.
      pair =
        Grammar.partial
          (\(a, b) -> Just (ObjectRef.AllOf (a :| [b])))
          (\r -> case r of ObjectRef.AllOf (a :| [b]) -> Just (a, b); _ -> Nothing)
          (Grammar.both (Grammar.after card " and ") card)
      between first g final = Grammar.before first (Grammar.after g final)
      unregenerated g = Grammar.choice . fmap (\word -> between "destroy " g (". " <> word <> " can't be regenerated"))
      named = Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it"))
      -- The card the source became is taken to be in your graveyard; what another
      -- creature became is in its owner's.
      -- An Aura another player owns went to their graveyard.
      interred = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = Target.becameSlot, EachCardFromAmong.filter = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)}
      buried = Grammar.choice [Grammar.embed (const interred) (const (Just Target.becameSlot)) Reference.remains, Grammar.admitting (\s r -> not (Reference.widowed s) && (r == ObjectRef.InSlot Target.selfSlot || Foldable.elem Target.selfSlot (Scope.antecedent s))) named]
      -- "That player" after it, its owner.
      owned e s = case e of
        Effect.MoveToZone m | ObjectRef.InSlot slot <- MoveToZone.ref m -> s {Scope.whom = Just (PlayerRef.HolderOfBound Holder.Owner Hop.Itself slot)}
        _ -> s
      -- An Aura leaves as its host does.
      itself = Grammar.admitting (\s _ -> Scope.permanent s && not (Reference.widowed s) && not (Set.member (Filter.HasSubtype Subtype.Aura) (Scope.kinds s) && Foldable.null (Scope.host s))) Reference.source
      one = Reference.inSlot (Grammar.choice [Reference.remains, Reference.again itself (Reference.pronoun "it"), Grammar.admitting (\s _ -> Maybe.isJust (Scope.departed s)) (Reference.pronoun "that card"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])
      those = Grammar.choice [Reference.pronouns "them", Reference.pronouns "those creatures", Reference.thoseTokens]
      many = Grammar.choice [Reference.inSlot (Grammar.choice [Reference.targetPermanent Oracle.Filter.Plural, those]), Reference.every "all " Oracle.Filter.Plural]
   in Grammar.choice
        [ destroy Regenerability.Regenerable (Grammar.before "destroy " Reference.objects),
          destroy Regenerability.CantBeRegenerated (unregenerated Reference.object ["it", "that creature"]),
          destroy Regenerability.CantBeRegenerated (unregenerated (Grammar.choice [Reference.every "all " Oracle.Filter.Plural, Reference.every "each " Oracle.Filter.Singular]) ["they", "those creatures"]),
          Reference.preferring (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.exactly ("exile " <> Reference.self) Effect.ExileThisSpell)) (put Zone.Exile (Grammar.before "exile " (Grammar.choice [Reference.objects, anyones]))),
          Grammar.embed detaining (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.admitting (\s _ -> Scope.permanent s) (between "exile " Reference.objects (" until " <> Reference.self <> " leaves the battlefield"))),
          returning,
          Reference.noting owned (put Zone.Hand (between "return " (Grammar.choice [one, Reference.jointly, Reference.hosting]) " to its owner's hand")),
          -- A spell returns itself from the stack.
          put Zone.Hand (between "return " (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.exactly Reference.self (ObjectRef.EachSpell Filter.IsSource))) " to its owner's hand"),
          put Zone.Hand (between "return " many " to their owners' hands"),
          put Zone.Hand (between "return " many " to their owner's hand"),
          put Zone.Hand (between "return " (Reference.every "each " Oracle.Filter.Singular) " to its owner's hand"),
          put Zone.Hand (between "return " (Reference.inSlot (Reference.targetCard PlayerRelation.Opponent Oracle.Filter.Singular)) " to their hand"),
          put Zone.Hand (between "return " yours " to your hand"),
          put Zone.Hand (between "return " pair " from your graveyard to your hand"),
          to Zone.Hand (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "return " buried " from your graveyard to your hand"),
          -- CR 712.11a.
          Reference.forgetting $
            Grammar.embed
              (\(r, riders) -> case moving Zone.Battlefield (Just Zone.Graveyard) LibraryPlacement.defaultValue r of Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = riders}; e -> e)
              (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m, MoveToZone.riders m); _ -> Nothing)
              (Grammar.both (between "return " buried " from your graveyard to the battlefield") (Grammar.admitting (const EntryRiders.transformed) (arriving Oracle.Filter.Singular))),
          -- The card becomes a new object (CR 400.7), which "it" would then be.
          put Zone.Battlefield (between "return " (Reference.forgetting yours) " to the battlefield"),
          -- "Choose target artifact card in your graveyard. ... Return the chosen card".
          Scope.rarely (put Zone.Battlefield (between "return " (Reference.forgetting (Reference.inSlot (Reference.pronoun "the chosen card"))) " to the battlefield")),
          at LibraryPosition.Top (between "put " one " on top of its owner's library"),
          at LibraryPosition.Top (between "put " yours " on top of your library"),
          at LibraryPosition.Bottom (between "put " one " on the bottom of its owner's library"),
          at LibraryPosition.Bottom (between "put " yours " on the bottom of your library"),
          sacrifice Sacrificer.EffectController (Grammar.before "sacrifice " (Reference.inSlot (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, those]))),
          sacrifice Sacrificer.PermanentController (Reference.inSlot (Grammar.choice [Grammar.after (Reference.pronoun "its") " controller sacrifices it", Grammar.after (Reference.possessed Reference.that) " controller sacrifices it"]))
        ]

-- | An exile that ends as the source leaves the battlefield (CR 610.3).
detaining :: ObjectRef.ObjectRef -> Effect
detaining ref = case moving Zone.Exile Nothing LibraryPlacement.defaultValue ref of
  Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.duration = Just (MoveDuration.UntilLeavesTheBattlefield Nothing)}
  e -> e

-- | "Return that card to the battlefield under its owner's control": what was
-- exiled before it, what has died, or what another ability of the source exiled
-- (CR 607.2a).
returning :: Grammar Effect
returning =
  let make (ref, riders) = case moving Zone.Battlefield Nothing LibraryPlacement.defaultValue ref of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = riders}
        e -> e
      match e = case e of
        Effect.MoveToZone m -> Just (MoveToZone.ref m, MoveToZone.riders m)
        _ -> Nothing
      returned number g = Grammar.both (Grammar.before "return " (Grammar.after g " to the battlefield")) (arriving number)
      -- What left the battlefield is the card it became.
      gone = Grammar.admitting (\s slot -> Foldable.elem slot Reference.arrivals && Maybe.isJust (Scope.departed s)) (Grammar.choice [Reference.pronoun "it", Reference.pronoun "that card"])
      linked = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Nothing, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      apiece literal = Grammar.admitting (\s _ -> Scope.permanent s && Scope.departed s == Just Target.selfSlot) (Grammar.exactly literal linked)
   in Reference.forgetting . Grammar.embed make match $
        Grammar.choice
          [ returned Oracle.Filter.Singular (Reference.inSlot (banished False ["it", "that card"])),
            Scope.rarely (returned Oracle.Filter.Singular (Reference.inSlot (banished False ["her"]))),
            returned Oracle.Filter.Plural (Reference.inSlot (banished True ["them", "those cards"])),
            Scope.rarely (returned Oracle.Filter.Singular (Reference.inSlot (banished False ["the exiled card"]))),
            Scope.rarely (returned Oracle.Filter.Plural (Reference.inSlot (banished True ["the exiled cards"]))),
            -- The source by name, which it exiled.
            Scope.rarely (returned Oracle.Filter.Singular (Reference.inSlot (Grammar.admitting (\s _ -> Scope.antecedent s == [Target.selfSlot]) (banished False [Reference.self])))),
            returned Oracle.Filter.Singular (Reference.inSlot gone),
            returned Oracle.Filter.Singular (apiece "the exiled card"),
            returned Oracle.Filter.Plural (apiece "the exiled cards")
          ]

-- | What was exiled last, by the words given.
banished :: Bool -> [String] -> Grammar SlotName.SlotName
banished several_ literals =
  let held s = foldMap (\(slot, number) -> Monad.guard (number == several_) *> [slot]) (Scope.exiled s)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting literals,
          Grammar.parse = \s t -> do
            slot <- Attempt.each (held s)
            ((), after, rest) <- Grammar.parse (Grammar.choice (fmap Grammar.word literals)) s t
            pure (slot, Reference.reading slot after, rest),
          Grammar.render = \s slot -> Monad.guard (Foldable.elem slot (held s)) *> fmap (\w -> (Text.pack w, Reference.reading slot s)) literals
        }

-- | How a permanent returns: tapped or not, under whose control (CR 110.2a) and
-- with what counters (CR 122.6).
arriving :: Oracle.Filter.Number -> Grammar (EntryRiders.EntryRiders Quantity.Quantity Ability)
arriving number =
  let owners = case number of
        Oracle.Filter.Singular -> [" under its owner's control"]
        Oracle.Filter.Plural -> [" under their owners' control", " under their owner's control"]
      those = case number of
        Oracle.Filter.Singular -> "it"
        Oracle.Filter.Plural -> "each of them"
      unstated = EntryRiders.under EntryRiders.defaultValue
      under = Grammar.spelled (fmap (\w -> (Text.pack w, EntryController.Stated Nothing)) owners <> [(Text.pack " under your control", unstated)])
      turned = Grammar.spelled [(Text.pack " tapped", (TapState.Tapped, False)), (Text.pack " transformed", (TapState.Untapped, True)), (Text.pack " tapped and transformed", (TapState.Tapped, True)), (Text.pack " converted", (TapState.Untapped, True))]
      counted = Grammar.partial (fmap Map.fromList . traverse (\(n, kind) -> Just (EntryCounter.unconditional kind, n))) (several_ . fmap (\(c, n) -> Monad.guard (Maybe.isNothing (EntryCounter.onlyIf c)) *> Just (n, EntryCounter.kind c)) . Map.toList) (Grammar.before " with " (Grammar.after (Grammar.listed "and" Syntax.Cost.tallied) (" on " <> those)))
      several_ cs = Monad.guard (not (Foldable.null cs)) *> sequenceA cs
      countered = Grammar.choice [Grammar.exactly "" Map.empty, counted]
   in Grammar.embed
        (\((tapped, transformed), (who, cs)) -> EntryRiders.defaultValue {EntryRiders.tapped = tapped, EntryRiders.transformed = transformed, EntryRiders.under = who, EntryRiders.counters = cs})
        (\r -> Just ((EntryRiders.tapped r, EntryRiders.transformed r), (EntryRiders.under r, EntryRiders.counters r)))
        (Grammar.both (Grammar.choice [Grammar.exactly "" (TapState.Untapped, False), turned]) (Grammar.both (Grammar.choice [Grammar.exactly "" unstated, under]) countered))

-- | An instruction whose objects later words may name, read both without a slot
-- for them and with one, where more is said. 'mode' drops the readings with a
-- slot no words read.
filling :: String -> (Effect -> Maybe SlotName.SlotName) -> (Maybe SlotName.SlotName -> Effect -> Effect) -> (SlotName.SlotName -> Effect -> Scope.Scope -> Scope.Scope) -> Grammar Effect -> Grammar Effect
filling name get set named g =
  let numbered = fmap (SlotName.MkSlotName . Text.pack) (name : fmap (\n -> name <> show n) [2 :: Integer ..])
      filled slot e s = named slot e s {Scope.filled = Set.insert slot (Scope.filled s)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (e, after, rest) <- Grammar.parse g s t
            let bound = do
                  Monad.guard (Text.length rest > 1 && Maybe.isNothing (get e))
                  slot <- take 1 (filter (\n -> Set.notMember n (Scope.filled after)) numbered)
                  let final = filled slot e after
                  [(set (Just slot) e, final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
            Attempt.each ((e, after, rest) : bound),
          Grammar.render = \s e -> case get e of
            Nothing -> Grammar.render g s e
            Just slot -> fmap (fmap (filled slot e)) (Grammar.render g s (set Nothing e))
        }

-- | A move whose object later words may name: a card exiled, which may return,
-- or one put onto the battlefield, which is then "it".
exiling :: Grammar Effect -> Grammar Effect
exiling g =
  let zoned zone e = case e of
        Effect.MoveToZone m | MoveToZone.zone m == zone, Maybe.isNothing (MoveToZone.duration m) -> Just m
        _ -> Nothing
      set slot e = case e of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = slot}
        _ -> e
      -- A move elsewhere is offered no slot.
      get zone e = maybe (Just (SlotName.MkSlotName Text.empty)) MoveToZone.slot (zoned zone e)
      numerous s = Scope.plural s || Maybe.isJust (Scope.gathered s)
      away slot _ s = s {Scope.exiled = Just (slot, numerous s)}
      back slot _ s = s {Scope.antecedent = [slot], Scope.arrived = Just slot, Scope.called = [], Scope.gathered = Nothing, Scope.plural = maybe (Scope.plural s) snd (Scope.exiled s), Scope.exiled = Nothing}
      within zone name named base =
        let whole = filling name (get zone) set named base
         in whole {Grammar.render = \s e -> if Maybe.isJust (zoned zone e) then Grammar.render whole s e else Grammar.render base s e}
   in within Zone.Battlefield "returned" back (within Zone.Exile "exiled" away g)

-- | "Remove a +1/+1 counter from it" (CR 122.1).
uncounting :: Grammar Effect
uncounting =
  Grammar.embed
    (\((n, kind), slot) -> Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = kind, RemoveCounters.quantity = n, RemoveCounters.ref = ObjectRef.InSlot slot, RemoveCounters.tally = Nothing})
    (\e -> case e of Effect.RemoveCounters r | ObjectRef.InSlot slot <- RemoveCounters.ref r -> Just ((RemoveCounters.quantity r, RemoveCounters.kind r), slot); _ -> Nothing)
    (Grammar.before "remove " (Grammar.both (Grammar.after Syntax.Cost.tallied " from ") (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])))

-- | "Untap up to two target creatures and up to two target lands", an
-- instruction for each.
untapping :: Grammar [Effect]
untapping =
  let each :: Grammar Effect
      each = Grammar.embed Effect.Untap (\e -> case e of Effect.Untap r -> Just r; _ -> Nothing) (Reference.inSlot (Grammar.choice (fmap Reference.targetPermanent [Oracle.Filter.Singular, Oracle.Filter.Plural])))
   in Grammar.partial (\(a, b) -> Just [a, b]) (\es -> case es of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.before "untap " (Grammar.both (Grammar.after each " and ") each))

-- | What changes a permanent's status or face (CR 110.5, CR 701.27).
status :: Grammar Effect
status =
  Grammar.choice
    [ Grammar.embed (Effect.Tap . Tap.plain) (\e -> case e of Effect.Tap t -> Just (Tap.ref t); _ -> Nothing) (Grammar.before "tap " Reference.objects),
      Grammar.embed Effect.Untap (\e -> case e of Effect.Untap r -> Just r; _ -> Nothing) (Grammar.before "untap " Reference.objects),
      -- CR 701.35a.
      Grammar.embed Effect.Detain (\e -> case e of Effect.Detain r -> Just r; _ -> Nothing) (Grammar.before "detain " Reference.objects),
      -- CR 701.15a.
      Grammar.embed Effect.Goad (\e -> case e of Effect.Goad r -> Just r; _ -> Nothing) (Grammar.before "goad " Reference.objects),
      Grammar.embed Effect.Transform (\e -> case e of Effect.Transform r -> Just r; _ -> Nothing) (Grammar.before "transform " (Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it")))),
      -- CR 701.28a, CR 710.4.
      Grammar.embed Effect.Convert (\e -> case e of Effect.Convert r -> Just r; _ -> Nothing) (Grammar.before "convert " (Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it")))),
      Grammar.embed Effect.Flip (\e -> case e of Effect.Flip r -> Just r; _ -> Nothing) (Grammar.before "flip " (Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it")))),
      -- CR 723.3a.
      Grammar.embed
        (\slot -> Effect.Designate Designate.MkDesignate {Designate.designation = Designation.Prepared, Designate.slot = slot, Designate.value = Nothing})
        (\e -> case e of Effect.Designate d -> Just (Designate.slot d); _ -> Nothing)
        (Grammar.after (Reference.again Reference.source (Reference.pronoun "it")) " becomes prepared"),
      Grammar.embed (regenerate . matching) regenerated (Grammar.before "regenerate " (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.targetPermanent Oracle.Filter.Singular])),
      Grammar.embed regenerateHost (\e -> case e of Effect.ForEach f -> Just (ForEach.ref f); _ -> Nothing) (Grammar.before "regenerate " Reference.host)
    ]

-- | The host is named as this resolves, so that the shield stays on it.
regenerateHost :: ObjectRef.ObjectRef -> Effect
regenerateHost ref =
  let slot = SlotName.MkSlotName (Text.pack "regenerated")
   in Effect.ForEach
        ForEach.MkForEach
          { ForEach.ref = ref,
            ForEach.members = LoopMembers.Every,
            ForEach.slot = slot,
            ForEach.body = Seq.singleton (regenerate (Just (Filter.IsBound slot))),
            ForEach.individually = False,
            ForEach.payGate = Nothing,
            ForEach.outcomes = Map.empty,
            ForEach.order = LoopOrder.Apnap
          }

-- | A regeneration shield (CR 701.19), whose filter names any permanent but the
-- source.
regenerate :: Maybe Noun.Conjunct -> Effect
regenerate f =
  Effect.Replace
    Replace.MkReplace
      { Replace.duration = Duration.UntilEndOfTurn,
        Replace.uses = Uses.Once,
        Replace.origin = ReplacementOrigin.Other,
        Replace.condition = Nothing,
        Replace.effect = ReplacementEffect.DestructionR DestructionR.MkDestructionR {DestructionR.matching = f, DestructionR.rewrite = DestructionRewrite.Regenerate Seq.empty}
      }

matching :: SlotName.SlotName -> Maybe Noun.Conjunct
matching slot = if slot == Target.selfSlot then Nothing else Just (Filter.IsBound slot)

regenerated :: Effect -> Maybe SlotName.SlotName
regenerated e = case e of
  Effect.Replace r | ReplacementEffect.DestructionR d <- Replace.effect r -> case DestructionR.matching d of
    Nothing -> Just Target.selfSlot
    Just (Filter.IsBound slot) -> Just slot
    _ -> Nothing
  _ -> Nothing

-- | "Put two +1/+1 counters on target creature" (CR 122), or placements on
-- several objects, one instruction all the same (CR 608.2f): "put a +1/+1
-- counter on that creature and a +1/+1 counter on this creature".
counters :: Grammar Effect
counters =
  let match e = case e of
        Effect.PutCounters p -> Just (PutCounters.parts p)
        _ -> Nothing
   in Grammar.embed putting match (Grammar.partial NonEmpty.nonEmpty (Just . NonEmpty.toList) (Grammar.before "put " (Grammar.listed "and" placed)))

-- | The placements of one instruction.
putting :: NonEmpty PutCountersPart.PutCountersPart -> Effect
putting (part :| also) =
  Effect.PutCounters
    PutCounters.MkPutCounters
      { PutCounters.kind = PutCountersPart.kind part,
        PutCounters.alternatives = PutCountersPart.alternatives part,
        PutCounters.quantity = PutCountersPart.quantity part,
        PutCounters.ref = PutCountersPart.ref part,
        PutCounters.totalAtMost = Nothing,
        PutCounters.slot = Nothing,
        PutCounters.putter = Nothing,
        PutCounters.also = also
      }

-- | So many +1/+1 counters on what a slot holds.
growing :: Quantity.Quantity -> SlotName.SlotName -> Effect
growing n slot = putting (PutCountersPart.MkPutCountersPart {PutCountersPart.kind = CounterKind.PlusOnePlusOne, PutCountersPart.alternatives = [], PutCountersPart.quantity = n, PutCountersPart.ref = ObjectRef.InSlot slot} :| [])

several :: [a] -> Maybe [a]
several = Monad.mfilter ((> 1) . Foldable.length) . Just

-- | "A +1/+1 counter on it".
placed :: Grammar PutCountersPart.PutCountersPart
placed =
  let -- "A number of +1/+1 counters on ~ equal to its power".
      equal told =
        Grammar.partial
          (\((kind, r), n) -> Just (n, (kind, r)))
          (\(n, (kind, r)) -> Monad.guard (told n) *> Just ((kind, r), n))
          (Grammar.both (Grammar.before "a number of " (Grammar.both (Grammar.after Syntax.Cost.counterKind " counters on ") Reference.bearer)) (Grammar.before " equal to " Count.amount))
      computed n = case n of
        Quantity.Literal _ -> False
        Quantity.InSlot _ -> False
        _ -> True
      -- "Equal to the number of security votes", the votes being in a slot.
      held n = case n of
        Quantity.InSlot _ -> True
        _ -> False
      on =
        Grammar.partial
          (\((n, kind), r) -> Just (n, (kind, r)))
          (\(n, (kind, r)) -> Just ((n, kind), r))
          (Grammar.both (Grammar.after Syntax.Cost.tallied " on ") Reference.bearer)
   in Grammar.embed
        (\(n, (kind, r)) -> PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = Count.sourced n, PutCountersPart.ref = r})
        (\part -> Just (Count.unsourced (PutCountersPart.quantity part), (PutCountersPart.kind part, PutCountersPart.ref part)))
        (Grammar.choice [on, Count.perEach on, equal computed, Scope.rarely (equal held)])

-- | "Counter target spell" (CR 701.6).
stack :: Grammar Effect
stack =
  Grammar.embed
    (\r -> Effect.Counter Counter.MkCounter {Counter.ref = r, Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing})
    (\e -> case e of Effect.Counter c -> Just (Counter.ref c); _ -> Nothing)
    (Grammar.before "counter " (Reference.inSlot (Grammar.choice [Reference.targetSpell, Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it"), Reference.thatSpell])))

-- | "Target creature can't block this turn", "it doesn't untap during its
-- controller's untap step for as long as ~ remains tapped".
prohibited :: Grammar Effect
prohibited =
  let one = Reference.inSlot (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])
      many = Reference.inSlot (Grammar.choice [Reference.targetPermanent Oracle.Filter.Plural, Reference.pronouns "they", Reference.pronouns "those creatures"])
      block = Grammar.before " can't block" (Grammar.choice [Grammar.exactly " this turn" Duration.UntilEndOfTurn, Grammar.admitting (const (/= Duration.UntilEndOfTurn)) Time.trailing])
      -- The next untap step alone is worded otherwise, so this lasts longer.
      untap words_ = Grammar.before words_ Time.lingering
      said what = Grammar.partial (\(r, d) -> Just (r, (what, d))) (\(r, (w, d)) -> Monad.guard (w == what) *> Just (r, d))
   in Grammar.embed
        (\(r, (what, d)) -> Effect.Prohibit Prohibit.MkProhibit {Prohibit.what = what, Prohibit.duration = d, Prohibit.affected = RestrictedCreatures.Named r})
        (\e -> case e of Effect.Prohibit p | RestrictedCreatures.Named r <- Prohibit.affected p -> Just (r, (Prohibit.what p, Prohibit.duration p)); _ -> Nothing)
        ( Grammar.choice
            [ said Prohibition.Block (Grammar.both (Grammar.choice [one, many]) block),
              -- CR 701.19c.
              said Prohibition.Regenerate (Grammar.both (Grammar.choice [one, many]) (Grammar.exactly " can't be regenerated this turn" Duration.UntilEndOfTurn)),
              said (Prohibition.Untap UntapScope.UntapStep) (Grammar.both one (untap " doesn't untap during its controller's untap step")),
              said (Prohibition.Untap UntapScope.UntapStep) (Grammar.both many (untap " don't untap during their controllers' untap steps"))
            ]
        )

-- | "~ assigns no combat damage this turn" (CR 510.1a).
harmless :: Grammar Effect
harmless =
  Grammar.embed
    (\slot -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.AssignCombatDamage CombatDamageAmount.NoCombatDamage, ModifyTarget.ref = ObjectRef.InSlot slot, ModifyTarget.each = Nothing})
    (\e -> case e of Effect.ModifyTarget m | ObjectRef.InSlot slot <- ModifyTarget.ref m -> Just slot; _ -> Nothing)
    (Grammar.after (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that]) " assigns no combat damage this turn")

-- | "Target creature can't be blocked this turn except by Walls" (CR 509.1b).
unblockable :: Grammar Effect
unblockable =
  let named = [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular, Reference.targetPermanent Oracle.Filter.Plural, Reference.pronouns "they"]
   in unblocked (Grammar.choice named) " can't be blocked"

-- | That whoever the words before name can't be blocked, in the words given.
unblocked :: Grammar SlotName.SlotName -> String -> Grammar Effect
unblocked who literal =
  let make (slot, f) = Effect.ForbidBeingBlocked ForbidBeingBlocked.MkForbidBeingBlocked {ForbidBeingBlocked.duration = Duration.UntilEndOfTurn, ForbidBeingBlocked.affected = Filter.IsBound slot, ForbidBeingBlocked.blockers = f, ForbidBeingBlocked.allowed = 0}
      match e = case e of
        Effect.ForbidBeingBlocked f | Filter.IsBound slot <- ForbidBeingBlocked.affected f, ForbidBeingBlocked.allowed f == 0 -> Just (slot, ForbidBeingBlocked.blockers f)
        _ -> Nothing
      excepting = Grammar.admitting (const (\f -> case f of Filter.Not _ -> True; _ -> False)) Static.blockers
   in Grammar.embed make match $
        Grammar.both who (Grammar.choice [Grammar.before literal (Grammar.after Static.blockers " this turn"), Grammar.before (literal <> " this turn") excepting])

-- | Instructions of a word or two of their own.
special :: Grammar Effect
special =
  let spell = Reference.inSlot (Grammar.choice [Reference.targetSpell, Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it"), Reference.thatSpell])
      copied = Grammar.before "copy " (Grammar.choice (fmap (Grammar.after spell) [". you may choose new targets for the copy", ", and you may choose new targets for the copy"]))
      copy r = Effect.CopyStackObject CopyStackObject.MkCopyStackObject {CopyStackObject.ref = r, CopyStackObject.targets = CopyTargets.ChosenByController, CopyStackObject.quantity = CopyStackObject.defaultQuantity, CopyStackObject.copier = CopyStackObject.defaultCopier, CopyStackObject.exceptions = [], CopyStackObject.slot = Nothing, CopyStackObject.carrier = Nothing}
      replicated how = Effect.CopyStackObject CopyStackObject.MkCopyStackObject {CopyStackObject.ref = ObjectRef.EachOnStack Filter.IsSource, CopyStackObject.targets = how, CopyStackObject.quantity = Quantity.Recorded PlayerRecord.CommanderCasts Reference.you, CopyStackObject.copier = CopyStackObject.defaultCopier, CopyStackObject.exceptions = [], CopyStackObject.slot = Nothing, CopyStackObject.carrier = Nothing}
      empower n = Effect.Amass Amass.MkAmass {Amass.player = Reference.you, Amass.quantity = n, Amass.kind = AmassKind.EmpowerJace, Amass.slot = Nothing}
      numbered name make match = Grammar.embed make match (Grammar.before (name <> " ") Number.amount)
   in Grammar.choice
        [ Grammar.exactly ("abandon " <> Reference.self) Effect.Abandon,
          Grammar.exactly "proliferate" (Effect.Proliferate Nothing),
          Grammar.exactly "populate" (Effect.Populate Nothing),
          Grammar.exactly "learn" Effect.Learn,
          Grammar.exactly "time travel" Effect.TimeTravel,
          Grammar.exactly "recruit" Effect.Recruit,
          Grammar.exactly "venture into the dungeon" (Effect.Venture Nothing),
          Grammar.exactly "open an Attraction" Effect.OpenAttraction,
          Grammar.exactly "roll to visit your Attractions" Effect.RollToVisit,
          numbered "bolster" (\n -> Effect.Bolster (Bolster.MkBolster n Nothing)) (\e -> case e of Effect.Bolster (Bolster.MkBolster n Nothing) -> Just n; _ -> Nothing),
          numbered "adapt" Effect.Adapt (\e -> case e of Effect.Adapt n -> Just n; _ -> Nothing),
          -- CR 701.66a, CR 701.41a: each announces targets its words leave unsaid.
          Grammar.embed
            (\(n, slot) -> Effect.Earthbend Earthbend.MkEarthbend {Earthbend.quantity = n, Earthbend.ref = ObjectRef.InSlot slot})
            (\e -> case e of Effect.Earthbend b | ObjectRef.InSlot slot <- Earthbend.ref b -> Just (Earthbend.quantity b, slot); _ -> Nothing)
            (Grammar.before "earthbend " (Grammar.both Number.amount Reference.earthbent)),
          Grammar.embed
            (growing (Quantity.Literal 1))
            (\e -> case e of Effect.PutCounters p | ObjectRef.InSlot slot <- PutCounters.ref p -> Just slot; _ -> Nothing)
            (Grammar.before "support " Reference.supported),
          Grammar.embed copy (\e -> case e of Effect.CopyStackObject c -> Just (CopyStackObject.ref c); _ -> Nothing) copied,
          -- CR 903.8. A spell copies itself on the stack.
          Grammar.before "copy it for each time you've cast your commander from the command zone this game" $
            Grammar.admitting (\s _ -> Scope.antecedent s == [Target.selfSlot]) (Grammar.choice [Grammar.exactly "" (replicated CopyTargets.Copied), Grammar.exactly ". you may choose new targets for the copies" (replicated CopyTargets.ChosenByController)]),
          Grammar.embed empower (\e -> case e of Effect.Amass a -> Just (Amass.quantity a); _ -> Nothing) (Grammar.before "empower Jace " Number.amount)
        ]

-- | What a permanent is said to do: "~ explores", "it connives", "it fights
-- target creature you don't control" (CR 701.44a, CR 701.50a, CR 701.14a).
acts :: Mood -> Grammar Effect
acts mood =
  let verb number base third = if mood == Had || number == Oracle.Filter.Plural then " " <> base else " " <> third
      doing :: String -> String -> Grammar ObjectRef.ObjectRef
      doing base third = Grammar.choice (fmap (\number -> Grammar.after (Reference.subject number) (verb number base third)) [Oracle.Filter.Singular, Oracle.Filter.Plural])
      explores = Grammar.choice [doing "explore" "explores", doing "explore again" "explores again"]
      -- CR 701.50d: "connives" is "connives 1".
      connived = Grammar.choice [Grammar.exactly "" (Quantity.Literal 1), Grammar.admitting (const (/= Quantity.Literal 1)) (Grammar.before " " Number.amount)]
      fighter =
        Grammar.choice
          [ Grammar.partial (\slot -> Just (slot, Hop.Itself)) (\(slot, hop) -> Monad.guard (hop == Hop.Itself) *> Just slot) (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular]),
            Grammar.partial (const (Just (Target.selfSlot, Hop.Host))) (\f -> Monad.guard (f == (Target.selfSlot, Hop.Host)) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) Reference.hosting
          ]
   in Grammar.choice
        [ Grammar.embed Effect.Explore (\e -> case e of Effect.Explore r -> Just r; _ -> Nothing) explores,
          Grammar.embed
            (\(r, n) -> Effect.Connive Connive.MkConnive {Connive.quantity = n, Connive.ref = r})
            (\e -> case e of Effect.Connive c -> Just (Connive.ref c, Connive.quantity c); _ -> Nothing)
            (Grammar.both (doing "connive" "connives") connived),
          Grammar.embed
            (\((first, hop), second) -> Effect.Fight Fight.MkFight {Fight.first = first, Fight.second = second, Fight.hop = hop, Fight.excessTally = Nothing, Fight.paired = False})
            (\e -> case e of Effect.Fight f -> Just ((Fight.first f, Fight.hop f), Fight.second f); _ -> Nothing)
            (Grammar.both (Grammar.after fighter (verb Oracle.Filter.Singular "fight" "fights" <> " ")) (Reference.targetPermanent Oracle.Filter.Singular))
        ]

-- | One action done over, each time an instruction of its own (CR 608.2c):
-- "investigate twice".
repeated :: Grammar [Effect]
repeated =
  let verbs = Grammar.choice [Grammar.exactly "investigate" (investigated Reference.you), Grammar.exactly "proliferate" (Effect.Proliferate Nothing), Grammar.exactly "populate" (Effect.Populate Nothing)]
      times = Grammar.spelled ((Text.pack "twice", 2) : fmap (\n -> (Prose.cardinal n <> Text.pack " times", n)) [3 .. 5])
   in Grammar.partial
        (\(e, n) -> Just (List.genericReplicate n e))
        (\es -> case es of e : _ | Foldable.all (== e) es -> Just (e, List.genericLength es); _ -> Nothing)
        (Grammar.both (Grammar.after verbs " ") (times :: Grammar Integer))

-- | One Clue (CR 701.16a).
investigated :: PlayerRef.PlayerRef -> Effect
investigated who = Effect.Create (creating who EntryRiders.defaultValue (Quantity.Literal 1) Predefined.clue) {Create.investigate = True}

-- | So many of a token, created by a player.
creating :: PlayerRef.PlayerRef -> EntryRiders.EntryRiders Quantity.Quantity Ability -> Quantity.Quantity -> Card.Card -> Create.Create Card.Card Ability
creating who riders n card = Create.MkCreate {Create.quantity = n, Create.card = card, Create.riders = riders, Create.slot = Nothing, Create.creator = who, Create.linked = False, Create.investigate = False, Create.die = Nothing, Create.triggeredAbilitiesOf = Nothing, Create.individually = False, Create.also = []}

-- | A change to what permanents are for a time (CR 611.2): power and toughness
-- first, then keywords and quoted abilities.
change :: Mood -> Grammar [Effect]
change mood =
  let make (r, ms) = fmap (\m -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = m, ModifyTarget.ref = r, ModifyTarget.each = Nothing}) ms
      modified e = case e of
        Effect.ModifyTarget m -> Just (ModifyTarget.ref m, ModifyTarget.modification m)
        _ -> Nothing
      match es = do
        ms <- traverse modified es
        case ms of
          (r, _) : _ -> Just (r, fmap snd ms)
          [] -> Nothing
      resized :: Grammar (Modification.Modification Ability)
      resized =
        Grammar.embed
          (\(p, t) -> Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Count.floored p) (Count.floored t)))
          (\m -> case m of Modification.ModifyPowerToughness c -> Just (Count.unfloored (ModifyPowerToughness.power c), Count.unfloored (ModifyPowerToughness.toughness c)); _ -> Nothing)
          Number.change
      -- "Gets +1/+1 for each creature you control", which the words put after a
      -- duration following it.
      increased = Grammar.partial multiplied divided (Grammar.both resized each)
      each = Grammar.before " for each " (Count.counting Oracle.Filter.Singular)
      multiplied (m, q) = case m of
        Modification.ModifyPowerToughness c -> fmap (Modification.ModifyPowerToughness . uncurry ModifyPowerToughness.MkModifyPowerToughness) (Count.resized Count.floored ((ModifyPowerToughness.power c, ModifyPowerToughness.toughness c), q))
        _ -> Nothing
      divided m = case m of
        Modification.ModifyPowerToughness c -> do
          ((p, t), q) <- Count.unresized (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c)
          Just (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t), Count.unfloored q)
        _ -> Nothing
      verbs number =
        let (gets, gains) = case number of
              Oracle.Filter.Singular | mood /= Had -> ((" gets ", [" gets an additional ", " also gets "]), (" gains ", [" also gains "]))
              _ -> ((" get ", [" get an additional ", " also get "]), (" gain ", [" also gain "]))
            opened (literal, others) g = Grammar.choice (Grammar.before literal g : fmap (\other -> Scope.rarely (Grammar.before other g)) others)
            grown = opened gets (Grammar.choice [resized, increased])
            keywords = opened gains (Static.granted quotation)
         in Grammar.choice
              [ -- What one thing alone is for each of, the words put last.
                Grammar.only (opened gets (Grammar.choice [resized, Scope.rarely increased])),
                -- "Gains trample and gets +2/+2".
                Grammar.partial (\(ks, p) -> Just (ks <> [p])) (\as -> case List.unsnoc as of Just (ks@(_ : _), p) -> Just (ks, p); _ -> Nothing) (Grammar.both keywords (Grammar.before " and" grown)),
                Grammar.embed (uncurry (:)) uncons (Grammar.both grown (Grammar.before " and" keywords)),
                keywords,
                Grammar.only (Grammar.before " " (Static.sturdy (if mood == Had then Oracle.Filter.Plural else number)))
              ]
      uncons as = case as of
        a : rest -> Just (a, rest)
        [] -> Nothing
      said number = Grammar.embed make match (Grammar.both (Reference.subject number) (verbs number))
      -- "Target Elf creature gets +2/+2 and has trample for as long as ~ remains
      -- tapped", which no other duration words so.
      having number =
        let (gets, has) = case number of
              Oracle.Filter.Singular -> (" gets ", "has ")
              Oracle.Filter.Plural -> (" get ", "have ")
            keywords = Grammar.before has (Static.granted quotation)
            worded = Grammar.choice [Grammar.before " " keywords, Grammar.embed (uncurry (:)) uncons (Grammar.both (Grammar.before gets resized) (Grammar.before " and " keywords))]
         in Grammar.embed make match (Grammar.both (Reference.subject number) worded)
      lingering :: Grammar ([Effect], Duration.Duration)
      lingering =
        let g :: Grammar ([Effect], Duration.Duration)
            g = Grammar.both (Grammar.choice [having Oracle.Filter.Singular, having Oracle.Filter.Plural]) Time.lingering
         in g {Grammar.parse = \s t -> Monad.guard (Text.isInfixOf (Text.pack "for as long as ") t) *> Grammar.parse g s t}
      together :: Grammar [Effect]
      -- Several subjects share one duration, or each has its own.
      together = Grammar.distinct (Grammar.chunked (Grammar.word " and ") one)
      one :: Grammar [Effect]
      one = Reference.wanting . Grammar.admitting (const (not . Foldable.any (maybe False severally_ . modified))) $ Grammar.choice [said Oracle.Filter.Plural, said Oracle.Filter.Singular]
      -- "Each attacking creature gets +1/+0 for each land defending player
      -- controls" is of each creature's own (CR 508.5a), which one number for all
      -- of them is not.
      severally_ (r, m) = case (r, m) of
        (ObjectRef.EachMatching _, Modification.ModifyPowerToughness c) -> Foldable.any defended (Foldable.concatMap SharedAmount.within [ModifyPowerToughness.power c, ModifyPowerToughness.toughness c])
        _ -> False
      defended q = case q of
        Quantity.Count c -> Foldable.elem (Filter.ControlledByRole PlayerRole.Defending) (Noun.conjuncts (Count.Type.filter c))
        _ -> False
      -- "Until end of turn, ~ gets +1/+0 and creatures you control gain trample",
      -- which 'together' reads.
      sharing :: Grammar [Effect]
      sharing =
        let sole es = Foldable.all (== fmap fst (Maybe.listToMaybe es >>= modified)) (fmap (fmap fst . modified) es)
            apart_ es = case List.span ((== fmap fst (Maybe.listToMaybe es >>= modified)) . fmap fst . modified) es of
              (a@(_ : _), b@(_ : _)) | sole b, not (Foldable.any quoting es) -> [(a, b)]
              _ -> []
         in (Grammar.before "until end of turn, " (Grammar.partial (Just . uncurry (<>)) (Maybe.listToMaybe . apart_) (Grammar.both one (Grammar.before " and " one)))) {Grammar.parse = \_ _ -> mempty}
      quoting e = case fmap snd (modified e) of
        Just (Modification.GainAbility _) -> True
        _ -> False
      saying wanted = Grammar.admitting (const ((== wanted) . Foldable.any quoting))
      -- One duration for all of it, which 'make' leaves at the end of the turn.
      dated es d = fmap (\e -> case e of Effect.ModifyTarget m -> Effect.ModifyTarget m {ModifyTarget.duration = d}; _ -> e) es
      undated es = do
        Effect.ModifyTarget m : _ <- Just es
        let d = ModifyTarget.duration m
            plain = dated es Duration.UntilEndOfTurn
        Monad.guard (dated plain d == es)
        Just (plain, d)
      lasting :: Grammar ([Effect], Duration.Duration) -> Grammar [Effect]
      lasting = Grammar.partial (Just . uncurry dated) undated
      leading = lasting (Grammar.partial (\(d, es) -> Just (es, d)) (\(es, d) -> Just (d, es)) (Grammar.both Time.leading together))
      -- "It gains haste": for good (CR 611.2a), said of what was named before.
      -- Of anything else a sentence with no duration may be missing one.
      settled s = Foldable.all (\e -> case fmap fst (modified e) of Just (ObjectRef.InSlot slot) -> Foldable.elem slot (Scope.antecedent s <> Scope.befallen s); _ -> False)
      whole = Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Attempt.at t (Monad.guard (Text.null t || Text.isPrefixOf (Text.pack ".") t) *> [(Duration.Indefinite, s, t)]), Grammar.render = \s d -> Monad.guard (d == Duration.Indefinite) *> [(Text.empty, s)]}
      following = Grammar.admitting (\s (es, d) -> d /= Duration.Indefinite || settled s es) (Grammar.both together (Grammar.choice [Time.trailing, whole]))
      -- "Gets +1/+1 until end of turn for each creature you control".
      each_ :: Grammar ([Effect], Duration.Duration)
      each_ =
        Grammar.mentioning " for each " $
          Grammar.partial
            (\((es, d), q) -> do [Effect.ModifyTarget m] <- Just es; n <- multiplied (ModifyTarget.modification m, q); Monad.guard (not (severally_ (ModifyTarget.ref m, n))); Just ([Effect.ModifyTarget m {ModifyTarget.modification = n}], d))
            (\(es, d) -> do [Effect.ModifyTarget m] <- Just es; (n, q) <- divided (ModifyTarget.modification m); Just (([Effect.ModifyTarget m {ModifyTarget.modification = n}], d), q))
            (Grammar.both (Grammar.both one Time.trailing) each)
   in -- A quoted ability comes last, so the duration is said before it.
      Grammar.choice
        ( (Monad.guard (mood == Stated) *> [saying True leading])
            <> [lasting each_, lasting following, lasting lingering]
            <> (Monad.guard (mood == Stated) *> [saying False leading, sharing])
        )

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
      -- Chosen as it is added, but for an activated ability's ('ofMana').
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
      ofChosen = Noun.having (Set.member Scope.Color) (Grammar.exactly "one mana of the chosen color" ManaProduction.Chosen)
      counted production suffix =
        Grammar.embed
          (\n -> add n production)
          (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a); _ -> Nothing)
          (Grammar.after (Grammar.choice [Number.literal Number.several, Number.x]) suffix)
      -- What a land was tapped for has more added to it (CR 605.4a).
      tapped s = Foldable.elem Trigger.manaSource (Scope.befallen s)
      produced :: Grammar Effect
      produced =
        Grammar.embed
          (const (add (Quantity.Literal 1) ManaProduction.ProducedByTapped))
          (const (Just Trigger.manaSource))
          (Grammar.before "one mana of any type " (Grammar.after (Grammar.admitting (const (== Trigger.manaSource)) Reference.that) " produced"))
      amounts :: Grammar [Effect]
      amounts =
        Grammar.choice
          [ Grammar.separated (Grammar.word "") typed,
            Grammar.only (Count.scaledBy (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a, e); _ -> Nothing) (\n e -> case e of Effect.AddMana a -> Effect.AddMana a {ManaAddition.count = n}; _ -> e) (Grammar.choice [typed, Scope.rarely (Grammar.before "an additional " typed)])),
            -- "Add an amount of {G} equal to ~'s power."
            Grammar.only (Grammar.embed (uncurry (flip add)) (\e -> case e of Effect.AddMana a -> Just (ManaAddition.production a, ManaAddition.count a); _ -> Nothing) (Grammar.both (Grammar.before "an amount of " (Grammar.embed ManaProduction.OfType (\p -> case p of ManaProduction.OfType t -> Just t; _ -> Nothing) symbol)) (Grammar.before " equal to " Count.amount))),
            picking (Grammar.choice [Grammar.separated (Grammar.word "") (Grammar.embed ManaProduction.OfType (\p -> case p of ManaProduction.OfType t -> Just t; _ -> Nothing) symbol), Grammar.partial (Just . pure) (\ps -> case ps of [p] -> Just p; _ -> Nothing) ofChosen]) (fmap (add (Quantity.Literal 1))) (const Just),
            -- "Add X {G} or X {W}".
            picking (Grammar.both (Grammar.after Number.x " ") symbol) (\(n, t) -> [add n (ManaProduction.OfType t)]) (\es ps -> case (es, ps) of ([Effect.AddMana a], [ManaProduction.OfType t]) -> Just (ManaAddition.count a, t); _ -> Nothing),
            Grammar.only (Grammar.embed (add (Quantity.Literal 1)) (\e -> case e of Effect.AddMana a -> Just (ManaAddition.production a); _ -> Nothing) ofChosen),
            Grammar.only (Noun.having (Set.member Scope.Color) (counted ManaProduction.Chosen " mana of the chosen color")),
            Grammar.only eitherKind,
            Grammar.only mixed,
            Grammar.only (Grammar.embed (uncurry add) (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a, ManaAddition.production a); _ -> Nothing) (Grammar.both (Grammar.after (Number.thatMuch "that much") " ") (Grammar.embed ManaProduction.OfType (\p -> case p of ManaProduction.OfType t -> Just t; _ -> Nothing) symbol))),
            Grammar.only (Grammar.exactly "one mana of any color" (add (Quantity.Literal 1) (ManaProduction.AnyColor ColorSpread.OneColor))),
            Grammar.only (counted (ManaProduction.AnyColor ColorSpread.OneColor) " mana of any one color"),
            Grammar.only (counted (ManaProduction.AnyColor ColorSpread.AnyCombination) " mana in any combination of colors"),
            Grammar.only produced
          ]
      more = Grammar.choice [Grammar.admitting (\s _ -> tapped s) (Grammar.before "an additional " amounts), amounts]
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

-- | A verb form: an instruction to you, or a statement about someone.
data Person
  = Imperative
  | Second
  | Third
  | -- | "You may have target player draw".
    Bare
  deriving (Bounded, Enum, Eq, Show)

-- | What a player does: draws, discards, mills, scries, surveils, gains or loses
-- life, gets counters, becomes the monarch or takes the initiative (CR 121,
-- 701.9, 701.17, 701.22, 701.25, 119, 122, 726, 727).
action :: Person -> PlayerRef.PlayerRef -> Grammar Effect
action person who =
  let verb base third = case person of
        Third -> third <> " "
        _ -> base <> " "
      plain = Number.counted "card" "cards"
      cards = Grammar.choice [plain, Count.scaled plain, Grammar.before "cards equal to " Count.amount]
      -- A draw step's own draw is what another adds to (CR 504.1).
      drawn = Grammar.choice [cards, Scope.rarely (Number.counted "additional card" "additional cards")]
      life = Grammar.choice [Count.scaled (Grammar.after Number.amount " life"), Grammar.after Number.measured " life", Grammar.before "life equal to " Count.amount, Count.halved (Grammar.exactly ("half " <> (case person of Third -> "their"; _ -> "your") <> " life") (Quantity.LifeTotal own))]
      -- Each of several has a life total of their own.
      own = case who of
        PlayerRef.Relative relation | relation /= PlayerRelation.You -> PlayerRef.Candidate
        _ -> who
      pair = PlayerQuantity.MkPlayerQuantity who
      draws, discards, mills, scries, surveils, gains, loses, forfeits, randomly, searches, gets :: Grammar Effect
      draws = Grammar.embed (\n -> Effect.Draw Draw.MkDraw {Draw.player = who, Draw.quantity = n, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing}) (\e -> case e of Effect.Draw d -> Just (Draw.quantity d); _ -> Nothing) (Grammar.before (verb "draw" "draws") drawn)
      discards = Grammar.embed (\n -> Effect.Discard (Discard.Counted CountedDiscard.MkCountedDiscard {CountedDiscard.player = who, CountedDiscard.quantity = n, CountedDiscard.discarded = Nothing, CountedDiscard.revealed = False})) (\e -> case e of Effect.Discard (Discard.Counted d) | not (CountedDiscard.revealed d) -> Just (CountedDiscard.quantity d); _ -> Nothing) (Grammar.before (verb "discard" "discards") cards)
      -- "Half their library, rounded down".
      halved = Grammar.choice $ do
        -- Each of several players has a library of their own to halve.
        Monad.guard (who == Reference.you || case who of PlayerRef.InSlot _ -> True; _ -> False)
        (literal, rounding) <- [("down", Rounding.Down), ("up", Rounding.Up)]
        pure (Grammar.exactly ("half " <> (if who == Reference.you then "your" else "their") <> " library, rounded " <> literal) (Quantity.Arithmetic (Arithmetic.Quotient Quotient.MkQuotient {Quotient.quantity = Quantity.Count (Count.members Zone.Library who (Filter.And [])), Quotient.divisor = Quantity.Literal 2, Quotient.rounding = rounding})))
      mills =
        let milled slot = Grammar.embed (\n -> Effect.Mill Mill.MkMill {Mill.player = who, Mill.quantity = n, Mill.tally = Nothing, Mill.slot = slot}) (\e -> case e of Effect.Mill m -> Just (Mill.quantity m); _ -> Nothing) (Grammar.before (verb "mill" "mills") (Grammar.choice [cards, halved]))
            among :: Grammar Effect
            among = Reference.noting (\_ s -> s {Scope.pile = Just (Pile.heap Scope.Milled who)}) (milled (Just Pile.milledSlot))
         in Grammar.foreseeing (Monad.guard (who == Reference.you) *> [" from among them ", " from among the milled cards", " from among the cards milled this way"]) among (milled Nothing)
      scries = Grammar.embed (Effect.Scry . pair) (\e -> case e of Effect.Scry q -> Just (PlayerQuantity.quantity q); _ -> Nothing) (Grammar.before (verb "scry" "scries") Number.amount)
      surveils = Grammar.embed (\n -> Effect.Surveil Surveil.MkSurveil {Surveil.player = who, Surveil.quantity = n, Surveil.slot = Nothing}) (\e -> case e of Effect.Surveil v -> Just (Surveil.quantity v); _ -> Nothing) (Grammar.before (verb "surveil" "surveils") Number.amount)
      gains = Grammar.embed (Effect.GainLife . pair) (\e -> case e of Effect.GainLife q -> Just (PlayerQuantity.quantity q); _ -> Nothing) (Grammar.before (verb "gain" "gains") life)
      loses = Grammar.embed (\n -> Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = who, LifeLoss.quantity = n, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}) (\e -> case e of Effect.LoseLife l -> Just (LifeLoss.quantity l); _ -> Nothing) (Grammar.before (verb "lose" "loses") life)
      forfeits = Grammar.exactly (verb "lose" "loses" <> "the game") (Effect.LoseGame who)
      -- CR 701.9b.
      randomly =
        Grammar.embed
          (\n -> Effect.Discard (Discard.These TheseDiscard.MkTheseDiscard {TheseDiscard.cards = ObjectRef.RandomCard RandomCard.MkRandomCard {RandomCard.zone = HiddenZone.Hand, RandomCard.player = who, RandomCard.filter = Filter.And [], RandomCard.count = n}, TheseDiscard.discarded = Nothing}))
          (\e -> case e of Effect.Discard (Discard.These d) | ObjectRef.RandomCard c <- TheseDiscard.cards d -> Just (RandomCard.count c); _ -> Nothing)
          (Grammar.before (verb "discard" "discards") (Grammar.after plain " at random"))
      searches = searched person who
      investigates, manifests, discovers, incubates, amasses, extra, shuffles, wins :: Grammar Effect
      investigates =
        let clues = Grammar.embed (\n -> Effect.Create (creating who EntryRiders.defaultValue n Predefined.clue) {Create.investigate = True}) (\e -> case e of Effect.Create c -> Just (Create.quantity c); _ -> Nothing)
            times = Grammar.after (Grammar.choice [Number.thatMuch "that many", Number.x]) " times"
         in Grammar.before (unspaced "investigate" "investigates") $
              clues (Grammar.choice [Grammar.exactly "" (Quantity.Literal 1), Grammar.before " " times, Grammar.before " for each " (Count.counting Oracle.Filter.Singular), Grammar.before " once for each " (Count.counting Oracle.Filter.Singular)])
      unspaced base third = if person == Third then third else base
      manifests = Grammar.exactly (verb "manifest" "manifests" <> "dread") (Effect.ManifestDread ManifestDread.MkManifestDread {ManifestDread.player = who, ManifestDread.quantity = Quantity.Literal 1, ManifestDread.slot = Nothing})
      discovers = Grammar.embed (\n -> Effect.Discover Discover.MkDiscover {Discover.player = who, Discover.quantity = n, Discover.slot = Nothing}) (\e -> case e of Effect.Discover d -> Just (Discover.quantity d); _ -> Nothing) (Grammar.before (verb "discover" "discovers") Number.amount)
      -- CR 701.53a.
      incubates =
        Grammar.embed
          (\n -> Effect.Create (creating who EntryRiders.defaultValue {EntryRiders.counters = Map.singleton (EntryCounter.unconditional CounterKind.PlusOnePlusOne) n} (Quantity.Literal 1) Predefined.incubator))
          (\e -> case e of Effect.Create c | [n] <- Map.elems (EntryRiders.counters (Create.riders c)) -> Just n; _ -> Nothing)
          (Grammar.before (verb "incubate" "incubates") Number.amount)
      -- CR 701.47a.
      amasses =
        Grammar.embed
          (\(kind, n) -> Effect.Amass Amass.MkAmass {Amass.player = who, Amass.quantity = n, Amass.kind = AmassKind.Army kind, Amass.slot = Nothing})
          (\e -> case e of Effect.Amass a | AmassKind.Army kind <- Amass.kind a -> Just (kind, Amass.quantity a); _ -> Nothing)
          (Grammar.before (verb "amass" "amasses") (Grammar.both (Grammar.after armies " ") Number.amount))
      armies = Grammar.spelled (Maybe.mapMaybe (\kind -> fmap (\word -> (Oracle.Filter.pluralOf word, kind)) (Subtype.creatureTypeWord kind)) [minBound .. maxBound])
      -- CR 500.7.
      extra = Grammar.exactly (verb "take" "takes" <> "an extra turn after this one") (Effect.TakeExtraTurn TakeExtraTurn.MkTakeExtraTurn {TakeExtraTurn.player = who, TakeExtraTurn.skips = Set.empty, TakeExtraTurn.count = TakeExtraTurn.defaultCount, TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn})
      -- CR 701.24a.
      shuffles = Grammar.choice [Grammar.exactly (unspaced "shuffle" "shuffles") (Effect.Shuffle who), Scope.rarely (Grammar.exactly (verb "shuffle" "shuffles" <> (if who == Reference.you then "your library" else "their library")) (Effect.Shuffle who))]
      wins = Grammar.exactly (verb "win" "wins" <> "the game") (Effect.WinGame who)
      keyworded = [investigates, manifests, discovers, incubates, amasses, extra, shuffles]
      crowned, leading :: [Grammar Effect]
      -- Only one player can be the monarch (CR 726.3) or have the initiative (CR
      -- 727.3).
      crowned = fmap (Grammar.exactly (verb "become" "becomes" <> "the monarch") . Effect.BecomeMonarch . Crowned.MkCrowned Crown.Monarch) $ case who of
        PlayerRef.InSlot slot -> [MonarchTarget.InSlot slot]
        _ -> Monad.guard (who == Reference.you) *> [MonarchTarget.TheController]
      leading = Monad.guard (who == Reference.you) *> [Grammar.exactly "take the initiative" (Effect.TakeTheInitiative InitiativeTarget.TheController)]
      gets = Grammar.before (verb "get" "gets") (Grammar.choice (fmap (tokened who) [minBound .. maxBound]))
      spoken = [gains, loses, draws, discards, mills, scries, surveils, forfeits, wins, randomly, searches, gets] <> keyworded <> crowned <> leading
      sacrifices :: Grammar Effect
      -- CR 701.21a: the player chooses, whether or not the words say so.
      sacrifices =
        Grammar.embed
          (\(n, f) -> Effect.PlayerSacrifices PlayerSacrifices.MkPlayerSacrifices {PlayerSacrifices.players = case who of PlayerRef.InSlot slot -> PlayerRef.EachInSlot slot; _ -> who, PlayerSacrifices.who = Nothing, PlayerSacrifices.filter = f, PlayerSacrifices.also = [], PlayerSacrifices.quantity = n, PlayerSacrifices.permanents = Nothing, PlayerSacrifices.buried = Nothing, PlayerSacrifices.selection = CardSelection.ByChoice})
          (\e -> case e of Effect.PlayerSacrifices c -> Just (PlayerSacrifices.quantity c, PlayerSacrifices.filter c); _ -> Nothing)
          (Grammar.admitting (const (Foldable.notElem (Filter.Not Filter.IsSource) . Noun.conjuncts . snd)) . Grammar.before (verb "sacrifice" "sacrifices") $ offered)
      offerings :: Grammar (Quantity.Quantity, Noun.Conjunct)
      offerings =
        Grammar.choice
          [ Grammar.partial (\f -> Just (Quantity.Literal 1, f)) (\(n, f) -> Monad.guard (n == Quantity.Literal 1) *> Just f) (Syntax.Cost.articled Noun.Permanent),
            Grammar.both (Grammar.after Number.manifold " ") (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
          ]
      -- "A creature of their choice for each blood counter on ~".
      offered = Grammar.choice [chosenBy offerings, Count.perEach (chosenBy offerings)]
      chosenBy g = if who == Reference.you then g else Grammar.choice [Grammar.after g " of their choice", Scope.rarely g]
      shelved = Monad.guard (person == Third || who == Reference.you) *> Library.performs who
   in Grammar.choice . (<> shelved) $ case person of
        -- "Gain 3 life" is no instruction Oracle text gives; "you gain" is.
        Imperative -> [sacrifices, draws, discards, mills, scries, surveils, randomly, searches] <> keyworded
        Third -> sacrifices : Pile.turns who : spoken
        -- What you may do and act on having done is read as a cost.
        Second -> Scope.rarely (Reference.laxly sacrifices) : spoken
        Bare -> spoken

-- | The counters of one kind a player gets (CR 122.1), of which energy and
-- tickets go by their symbols (CR 107.14, CR 107.17).
tokened :: PlayerRef.PlayerRef -> PlayerCounterKind.PlayerCounterKind -> Grammar Effect
tokened who kind =
  let word = Text.unpack (Cost.playerCounterWord kind)
      named = (Number.counted (word <> " counter") (word <> " counters"), "a number of " <> word <> " counters equal to ")
      sigil one = (Grammar.choice [Number.literal (Number.symbols one), Grammar.after (Grammar.choice [Number.thatMuch "that many", Number.x]) (" " <> one)], "an amount of " <> one <> " equal to ")
      (plain, equal) = case kind of
        PlayerCounterKind.Energy -> sigil "{E}"
        PlayerCounterKind.Ticket -> sigil "{TK}"
        PlayerCounterKind.Poison -> named
        PlayerCounterKind.Rad -> named
        PlayerCounterKind.Experience -> named
        PlayerCounterKind.Point -> named
        PlayerCounterKind.Contract -> named
   in Grammar.embed
        (\n -> Effect.GainPlayerCounters PlayerCounters.MkPlayerCounters {PlayerCounters.player = who, PlayerCounters.kind = kind, PlayerCounters.quantity = n, PlayerCounters.also = []})
        (\e -> case e of Effect.GainPlayerCounters c -> Just (PlayerCounters.quantity c); _ -> Nothing)
        (Grammar.choice [Count.scaled plain, plain, Grammar.before equal Count.amount])

-- | Where a search looks, whose words end with "for", and how it says a player
-- shuffles after.
data Searching = MkSearching
  { searching :: PlayerRef.PlayerRef,
    -- | Whose cards are looked through.
    searchedOf :: PlayerRef.PlayerRef,
    places :: Set.Set Zone.Zone,
    -- | "And/or", of which the player says which.
    eitherOf :: Bool
  }
  deriving (Eq, Ord, Show)

-- | "Search your library for a basic land card, put it onto the battlefield
-- tapped, then shuffle" (CR 701.23a, CR 701.24b), said of one player or of each
-- of several who may.
searched :: Person -> PlayerRef.PlayerRef -> Grammar Effect
searched person who = seeking person who found

-- | "Search your library for a card, put that card into your graveyard, then
-- shuffle", whose cards no destination of a search's own takes there.
buries :: Person -> PlayerRef.PlayerRef -> Grammar [Effect]
buries person who =
  let slot = SlotName.MkSlotName (Text.pack "found")
      interred e = case e of
        Effect.Search x -> [Effect.Search x {Search.slot = Just slot}, moving Zone.Graveyard Nothing LibraryPlacement.defaultValue (ObjectRef.InSlot slot), Effect.Shuffle who]
        _ -> [e]
      own s = Search.zones s == Set.singleton Zone.Library && Search.owner s == who
      sought es = case es of
        [Effect.Search x, _, _] | own x -> Just (Effect.Search x {Search.slot = Nothing})
        _ -> Nothing
      into verb your shuffling number = Grammar.choice (Monad.guard (shuffling == Own) *> [Grammar.partial (const (Just SearchDestination.Stay)) (\d -> Monad.guard (d == SearchDestination.Stay)) (inTurn [anyOf [", "] [" and "], Grammar.word (verb "put"), foundCards number, Grammar.word (" into " <> your <> " graveyard"), shuffled verb your shuffling])])
   in Grammar.partial (\e -> case e of Effect.Search x | own x -> Just (interred e); _ -> Nothing) (\es -> Monad.mfilter ((== es) . interred) (sought es)) (seeking person who into)

-- | A search, given what becomes of the cards it finds.
seeking :: Person -> PlayerRef.PlayerRef -> ((String -> String) -> String -> Shuffling -> Oracle.Filter.Number -> Grammar SearchDestination.SearchDestination) -> Grammar Effect
seeking person who becoming =
  let (searcher, own) = case who of
        PlayerRef.EachInSlot _ -> (who, PlayerRef.Candidate)
        PlayerRef.Relative relation | relation /= PlayerRelation.You -> (who, PlayerRef.Candidate)
        PlayerRef.EachPlayerExcept _ -> (who, PlayerRef.Candidate)
        _ -> (who, who)
      your = if who == Reference.you then "your " else "their "
      verb base = if person == Third then base <> (if base == "search" then "es " else "s ") else base <> " "
      alone = MkSearching {searching = searcher, searchedOf = own, places = Set.singleton Zone.Library, eitherOf = False}
      among owner = Grammar.choice $ do
        zones <- Foldable.concatMap List.permutations [[Zone.Library, Zone.Graveyard], [Zone.Library, Zone.Hand, Zone.Graveyard]]
        (joint, isEither) <- [(" and/or ", True), (" and ", False)]
        (front, final) <- foldMap pure (List.unsnoc (fmap named zones))
        let comma = if Foldable.length zones > 2 then "," else ""
        pure (Grammar.exactly (List.intercalate ", " front <> comma <> joint <> final) MkSearching {searching = searcher, searchedOf = owner, places = Set.fromList zones, eitherOf = isEither})
      named zone = case zone of
        Zone.Library -> "library"
        Zone.Hand -> "hand"
        _ -> "graveyard"
      -- Another's library, which you search.
      theirs =
        Grammar.depending
          (Grammar.choice [Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing) (Reference.possessed (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer])), Reference.possessed Reference.whomever, Reference.possessor])
          (pure . searchedOf)
          (\owner -> Grammar.before " " (Grammar.choice (Grammar.exactly "library" alone {searchedOf = owner} : [among owner])))
      where_ = Grammar.choice (Grammar.before your (Grammar.choice (Grammar.exactly "library" alone : [among own])) : (Monad.guard (person == Imperative) *> [theirs]))
      make s (((many, isUpTo), f), destination) =
        Effect.Search
          Search.MkSearch
            { Search.searcher = searching s,
              Search.owner = searchedOf s,
              Search.zones = places s,
              Search.outsideTheGame = False,
              Search.quantity = many,
              Search.filter = f,
              Search.descriptions = Seq.empty,
              Search.upTo = isUpTo,
              Search.destination = destination,
              Search.counters = Map.empty,
              Search.under = Nothing,
              Search.subject = Nothing,
              Search.slot = Nothing,
              Search.handSlot = Nothing,
              Search.librarySlot = Nothing,
              Search.differentIn = Set.empty,
              Search.exactly = False,
              Search.andOr = eitherOf s,
              Search.portion = Nothing,
              Search.selection = CardSelection.ByChoice,
              Search.total = Nothing,
              Search.sharing = Nothing
            }
      match e = case e of
        Effect.Search x -> Just (((Search.quantity x, Search.upTo x), Search.filter x), Search.destination x)
        _ -> Nothing
      told e = case e of
        Effect.Search x -> [MkSearching {searching = Search.searcher x, searchedOf = Search.owner x, places = Search.zones x, eitherOf = Search.andOr x}]
        _ -> []
      isOne ((many, _), _) = many == (Just (Quantity.Literal 1), False)
      ending s = becoming verb (if who == Reference.you then "your" else "their") (if searchedOf s /= own then Others else if eitherOf s then Whichever else Own)
   in Grammar.depending (Grammar.before (verb "search") (Grammar.after where_ " for ")) told $ \s ->
        Grammar.embed (make s) match $
          Grammar.choice
            [ Grammar.admitting (const isOne) (Grammar.both (Grammar.partial (\f -> Just ((Just (Quantity.Literal 1), False), f)) (Just . snd) oneSought) (ending s Oracle.Filter.Singular)),
              Grammar.admitting (const (not . isOne)) (Grammar.both manySought (ending s Oracle.Filter.Plural))
            ]

-- | One card looked for: "a basic land card", "a card named Forest", "a creature
-- card or a card named Forest".
oneSought :: Grammar Noun.Conjunct
oneSought =
  let -- "A card named Festering Newt or Bubbling Cauldron".
      named = Grammar.before "a card named " (Grammar.choice [titled, together titled titled])
      plain = Syntax.Cost.articled Noun.Card
      together a b = Grammar.partial (\(f, g) -> Just (Filter.Or [f, g])) (\f -> case f of Filter.Or [g, h] -> Just (g, h); _ -> Nothing) (Grammar.both (Grammar.after a " or ") b)
   in Grammar.choice [plain, named, Grammar.before "a card" sameName, together (Grammar.before "a card named " titled) (Grammar.before "a card named " titled), together (Syntax.Cost.single Noun.Card) named]

-- | A card of the name given (CR 201.2).
titled :: Grammar Noun.Conjunct
titled = Grammar.embed Filter.HasName (\f -> case f of Filter.HasName n -> Just n; _ -> Nothing) Noun.title

-- | "With the same name as that creature" (CR 201.2).
sameName :: Grammar Noun.Conjunct
sameName =
  let nouns = ["creature", "land", "permanent", "artifact", "enchantment", "card", "planeswalker"]
   in Grammar.before " with the same name as " $
        Grammar.embed
          (Filter.Shares Trait.Name . Anchor.Bound Nothing)
          (\f -> case f of Filter.Shares Trait.Name (Anchor.Bound Nothing slot) -> Just slot; _ -> Nothing)
          (Grammar.choice (Reference.thatSpell : fmap (\noun -> Reference.lastKnown (Reference.pronoun ("that " <> noun))) nouns))

-- | Several cards looked for: "up to two basic land cards", "three cards", "any
-- number of cards named Forest". "Up to" is left out where a quality is asked
-- for, which says as much (CR 701.23b).
manySought :: Grammar ((Maybe Quantity.Quantity, Bool), Noun.Conjunct)
manySought =
  let phrase = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)
      described = Grammar.choice [phrase, Grammar.before "cards named " titled, Grammar.before "cards" sameName]
      quality f = f /= Filter.And []
      counted isUpTo g = Grammar.embed (\(n, f) -> ((Just n, isUpTo), f)) (\((many, _), f) -> fmap (\n -> (n, f)) many) (Grammar.both (Grammar.after g " ") described)
      ceiling_ isUpTo = counted isUpTo (Grammar.before "up to " Number.manifold)
      unlimited isUpTo literal = Grammar.embed ((,) (Nothing, isUpTo)) (Just . snd) (Grammar.before literal described)
      asking wanted = Grammar.admitting (const ((== wanted) . quality . snd))
   in Grammar.choice
        [ counted False Number.manifold,
          asking True (ceiling_ False),
          asking False (ceiling_ True),
          Reference.laxly (asking True (ceiling_ True)),
          unlimited True "any number of ",
          unlimited False "all "
        ]

-- | Whose library is shuffled after a search, and when.
data Shuffling
  = -- | The searcher's own.
    Own
  | -- | The searcher's own, said in a sentence apart.
    Apart
  | -- | Another player's.
    Others
  | -- | The searcher's own, if it was looked through.
    Whichever
  deriving (Bounded, Enum, Eq, Show)

-- | What becomes of the cards a search finds, their player's verbs as given:
-- ", reveal it, put it into your hand, then shuffle".
found :: (String -> String) -> String -> Shuffling -> Oracle.Filter.Number -> Grammar SearchDestination.SearchDestination
found verb your shuffling number =
  let it = foundCards number
      ends = shuffled verb your shuffling
      control = if shuffling == Others then " under your control" else ""
      revealed = inTurn [anyOf [", "] [" and "], Grammar.word (verb "reveal"), it]
      -- What Oracle text joins with "and" it shuffles after in a sentence apart.
      put joints place = Grammar.choice (fmap (\(joint, end) -> inTurn [joint, Grammar.word (verb "put"), it, Grammar.word place, end]) joints)
      first = case shuffling of
        Own -> [(Grammar.word ", ", ends), (Grammar.word " and ", shuffled verb your Apart), (Scope.rarely (anyOf [", ", " and ", ". "] []), Scope.rarely (Grammar.choice [ends, shuffled verb your Apart]))]
        _ -> [(anyOf [" and "] [", ", ". "], ends)]
      later = [(anyOf (if shuffling == Whichever then [", and "] else [", "]) [", ", ", and ", " and ", ". ", ", then "], ends)]
      says words_ d = Grammar.partial (const (Just d)) (\x -> Monad.guard (x == d)) words_
      nth = Foldable.concatMap (\n -> fmap (\w -> (Text.unpack w, SearchDestination.Top (Integer.toNaturalSaturating (n - 1)))) (Prose.ordinal n)) [2 .. 10]
      top place = inTurn [Grammar.word (", then " <> verb "shuffle" <> "and " <> verb "put"), it, Grammar.word place]
      hand = " into " <> your <> " hand"
   in Grammar.choice $
        [ says (put first hand) SearchDestination.Hand,
          says (inTurn [revealed, put later hand]) SearchDestination.RevealThenHand,
          says (put first (" onto the battlefield" <> control)) SearchDestination.Battlefield,
          says (put first (" onto the battlefield tapped" <> control)) SearchDestination.BattlefieldTapped,
          says (inTurn [anyOf (if shuffling == Others then [" and ", ", "] else [", "]) [" and ", ", ", ". "], Grammar.word (verb "exile"), it, ends]) SearchDestination.Exile
        ]
          <> ( if shuffling == Own && number == Oracle.Filter.Singular
                 then
                   [ says (top " on top") (SearchDestination.Top 0),
                     says (inTurn [revealed, top " on top"]) SearchDestination.RevealThenTop
                   ]
                     <> fmap (\(place, d) -> says (top (" " <> place <> " from the top")) d) nth
                 else []
             )

-- | Any of the words given, the second read and not written.
anyOf :: [String] -> [String] -> Grammar ()
anyOf written others = Grammar.choice (fmap Grammar.word written <> fmap (Scope.rarely . Grammar.word) others)

-- | One after another.
inTurn :: [Grammar ()] -> Grammar ()
inTurn = Foldable.foldr1 (\a b -> Grammar.partial (const (Just ())) (const (Just ((), ()))) (Grammar.both a b))

-- | What a search found, after its verb.
foundCards :: Oracle.Filter.Number -> Grammar ()
foundCards number = case number of
  Oracle.Filter.Singular -> anyOf ["it", "that card", "the card"] []
  Oracle.Filter.Plural -> anyOf ["them", "those cards"] ["the cards"]

-- | The shuffle ending a search.
shuffled :: (String -> String) -> String -> Shuffling -> Grammar ()
shuffled verb your shuffling =
  let shuffle = List.dropWhileEnd (== ' ') (verb "shuffle")
   in case shuffling of
        Own -> anyOf [", then " <> shuffle, ", then " <> shuffle <> " " <> your <> " library"] []
        Apart -> anyOf (". then " <> shuffle : (Monad.guard (your == "their") *> [". then each player who searched their library this way shuffles"])) []
        Others -> anyOf [". then that player shuffles"] [", then that player shuffles", ". then the player shuffles", ", then the player shuffles"]
        Whichever -> anyOf [". if you search your library this way, shuffle"] []

-- | What one player does, one thing or several.
players :: Mood -> Grammar [Effect]
players mood =
  let person = if mood == Had then Bare else Third
      -- The player is read first and says who the rest is about.
      about = Grammar.depending (Grammar.after Reference.player " ") (foldMap actor . take 1) (performed person)
      aboutThem = Grammar.depending Reference.severally (foldMap actor . take 1) (performed Bare)
   in Grammar.choice
        ( (if mood == Stated then [performed Imperative Reference.you, Grammar.before "you " (performed Second Reference.you)] else [])
            <> [about, aboutThem]
        )

-- | 'action', and what is done in a number the words after may ask for: "each
-- opponent loses 3 life. You gain life equal to the life lost this way", "discard
-- any number of cards, then draw that many cards".
tallied :: Person -> PlayerRef.PlayerRef -> Grammar Effect
tallied person who =
  let one = Foldable.elem person [Imperative, Second, Bare] || (case who of PlayerRef.InSlot _ -> True; _ -> False)
      verb base third = if person == Third then third else base
      cards = Grammar.choice [Grammar.exactly "cards" (Filter.And []), Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)]
      shedding f = Effect.Discard (Discard.AnyNumber AnyNumberDiscard.MkAnyNumberDiscard {AnyNumberDiscard.player = who, AnyNumberDiscard.cards = AnyNumberMatching.MkAnyNumberMatching {AnyNumberMatching.filter = f, AnyNumberMatching.atMost = Nothing}, AnyNumberDiscard.discarded = Nothing})
      sheds, offers :: Grammar Effect
      sheds = Grammar.embed shedding (\e -> case e of Effect.Discard (Discard.AnyNumber d) -> Just (AnyNumberMatching.filter (AnyNumberDiscard.cards d)); _ -> Nothing) (Grammar.before (verb "discard any number of " "discards any number of ") cards)
      mine = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      offering f = Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect (ObjectRef.ChosenPermanents ChosenPermanents.MkChosenPermanents {ChosenPermanents.filter = Noun.conjunction (Noun.conjuncts f <> [mine]), ChosenPermanents.chooser = Reference.you, ChosenPermanents.count = HowMany.UpTo Nothing, ChosenPermanents.total = Nothing, ChosenPermanents.zone = Zone.Battlefield, ChosenPermanents.ownZones = Set.empty, ChosenPermanents.selection = CardSelection.ByChoice, ChosenPermanents.differentIn = Set.empty}) Sacrificer.EffectController Nothing Nothing)
      offered e = case e of
        Effect.Sacrifice x | ObjectRef.ChosenPermanents c <- SacrificeEffect.ref x, fs <- Noun.conjuncts (ChosenPermanents.filter c), Foldable.elem mine fs -> Just (Noun.conjunction (List.delete mine fs))
        _ -> Nothing
      phrase = Noun.phrase Noun.Permanent Oracle.Filter.Plural
      offers = Grammar.choice (Monad.guard (who == Reference.you) *> [Grammar.embed offering offered (Grammar.before "sacrifice any number of " (Grammar.choice [described, Grammar.after described " you control"]))])
      described = Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other phrase), phrase])
      -- "Reveal any number of blue cards in your hand" (CR 701.20a).
      seen = SlotName.MkSlotName (Text.pack "revealed")
      revealing f = Effect.Reveal Reveal.MkReveal {Reveal.ref = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = Reference.you, ChosenCardInHand.filter = f, ChosenCardInHand.count = HowMany.UpTo Nothing, ChosenCardInHand.onePer = Nothing}, Reveal.slot = Just seen, Reveal.revealer = Nothing}
      reveals :: [Grammar Effect]
      reveals = Monad.guard (who == Reference.you) *> [Reference.noting (\_ s -> s {Scope.shown = Just seen}) (Grammar.embed revealing (\e -> case e of Effect.Reveal r | ObjectRef.ChosenCardInHand c <- Reveal.ref r -> Just (ChosenCardInHand.filter c); _ -> Nothing) (Grammar.before "reveal any number of " (Grammar.after cards " in your hand")))]
      get e = case e of
        Effect.Discard (Discard.AnyNumber d) -> AnyNumberDiscard.discarded d
        Effect.LoseLife l -> LifeLoss.tally l
        Effect.Sacrifice x | ObjectRef.ChosenPermanents _ <- SacrificeEffect.ref x -> SacrificeEffect.sacrificed x
        _ -> Just (SlotName.MkSlotName Text.empty)
      set slot e = case e of
        Effect.Discard (Discard.AnyNumber d) -> Effect.Discard (Discard.AnyNumber d {AnyNumberDiscard.discarded = slot})
        Effect.LoseLife l -> Effect.LoseLife l {LifeLoss.tally = slot}
        Effect.Sacrifice x -> Effect.Sacrifice x {SacrificeEffect.sacrificed = slot}
        _ -> e
      noted slot e = case e of
        Effect.Discard _ -> Scope.tallying True ("card discarded", "cards discarded") (Quantity.BoundCount slot)
        Effect.LoseLife _ -> Scope.tallying False ("life lost", "life lost") (Quantity.InSlot slot)
        _ -> \s -> Foldable.foldr (\names -> Scope.tallying True names (Quantity.InSlot slot)) s (("permanent sacrificed", "permanents sacrificed") : foldMap named (offered e))
      -- "Creature sacrificed this way", of creatures alone.
      named f = case f of
        Filter.HasCardType t -> [(Text.unpack (Oracle.Filter.cardType Oracle.Filter.Singular t) <> " sacrificed", Text.unpack (Oracle.Filter.cardType Oracle.Filter.Plural t) <> " sacrificed")]
        _ -> []
      -- A slot only where later words ask for the number.
      asking name phrases kind g =
        let whole = filling name (\e -> if kind e then get e else Just (SlotName.MkSlotName Text.empty)) set noted g
            asks t = Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) (phrases :: [String])
         in g {Grammar.parse = \s t -> Grammar.parse (if asks t then whole else g) s t, Grammar.render = \s e -> if kind e && Maybe.isJust (get e) then Grammar.render whole s e else Grammar.render g s e}
      losing e = case e of
        Effect.LoseLife _ -> True
        _ -> False
   in Grammar.choice (asking "lost" ["life lost this way"] losing (action person who) : reveals <> (Monad.guard one *> [asking "discarded" ["discarded this way", "that many", "that much"] (const True) sheds, asking "sacrificed" ["sacrificed this way", "that many", "that much"] (const True) offers]))

-- | One thing a player does, or several run together: "mill two cards, draw two
-- cards, then discard two cards".
performed :: Person -> PlayerRef.PlayerRef -> Grammar [Effect]
performed person who =
  let g = tallied person who
      -- One "create" is one instruction, however many kinds it lists (CR 608.2f),
      -- its kinds entering alike.
      make ((tapped, attacking), (n, c) :| more) = Effect.Create (creating who EntryRiders.defaultValue {EntryRiders.tapped = tapped, EntryRiders.attacking = attacking} n c) {Create.also = fmap (uncurry CreatePart.MkCreatePart) more}
      alike ks = do
        (_, (tapped, _)) :| _ <- NonEmpty.nonEmpty ks
        Monad.guard (Foldable.all ((== tapped) . fst . snd) ks)
        fmap ((,) tapped) (NonEmpty.nonEmpty (fmap (fmap snd) ks))
      created :: Grammar Effect
      created =
        Grammar.embed
          make
          (\e -> case e of Effect.Create c -> Just ((EntryRiders.tapped (Create.riders c), EntryRiders.attacking (Create.riders c)), fmap (\part -> (CreatePart.quantity part, CreatePart.card part)) (Create.parts c)); _ -> Nothing)
          (Grammar.choice [forEach charging, Grammar.partial (\(tapped, ks) -> Just ((tapped, Nothing), ks)) (\((tapped, attacking), ks) -> Monad.guard (Maybe.isNothing attacking) *> Just (tapped, ks)) minted, charging])
      -- CR 508.4.
      charging =
        Grammar.mentioning "tapped and attacking" $
          Grammar.partial
            (\(tapped, ks) -> Monad.guard (tapped == TapState.Untapped) *> Just ((TapState.Tapped, Just EntryAttack.Chosen), ks))
            (\(how, ks) -> Monad.guard (how == (TapState.Tapped, Just EntryAttack.Chosen)) *> Just (TapState.Untapped, ks))
            (Grammar.choice [Grammar.admitting (const single) (Grammar.after minted " that's tapped and attacking"), Grammar.admitting (const (not . single)) (Grammar.after minted " that are tapped and attacking")])
      -- "That's tapped and attacking for each creature card in your graveyard".
      forEach = Grammar.partial (\(q, (how, c)) -> Just (how, (q, c) :| [])) (\(how, ks) -> case ks of (q, c) :| [] -> Just (q, (how, c)); _ -> Nothing) . Count.perEach . Grammar.partial (\(how, ks) -> case ks of (n, c) :| [] -> Just (n, (how, c)); _ -> Nothing) (\(n, (how, c)) -> Just (how, (n, c) :| []))
      single (_, (n, _) :| more) = n == Quantity.Literal 1 && Foldable.null more
      minted =
        Grammar.partial alike (\(tapped, ks) -> Just (fmap (fmap ((,) tapped)) (NonEmpty.toList ks))) (Grammar.listed "and" (Token.tokens quotation))
      -- Card data names no player where it is you.
      whose = if who == Reference.you then PlayerRef.Relative PlayerRelation.You else who
      emblem :: Grammar Effect
      emblem = Grammar.embed (\c -> Effect.CreateEmblem CreateEmblem.MkCreateEmblem {CreateEmblem.card = c, CreateEmblem.player = whose}) (\e -> case e of Effect.CreateEmblem c -> Just (CreateEmblem.card c); _ -> Nothing) (Token.emblem quotation)
   in Grammar.choice
        [ Grammar.only g,
          Grammar.embed (uncurry (:)) List.uncons (Grammar.both (if person == Third then Pile.turns who else Grammar.choice []) (Grammar.before ", then " Pile.puts)),
          buries person who,
          Grammar.before (if person == Third then "gets " else "get ") (Reference.forgetting (Grammar.only emblem)),
          Grammar.before (if person == Third then "creates " else "create ") (Grammar.only (minting (Reference.forgetting created))),
          Grammar.before (if person == Third then "creates " else "create ") (Grammar.only (minting (Reference.forgetting (duplicate who)))),
          Grammar.partial several several (Grammar.listed ", then" g),
          Grammar.partial several several (Grammar.listed "and" g),
          Grammar.partial (Monad.mfilter ((> 2) . Foldable.length) . Just) (Monad.mfilter ((> 2) . Foldable.length) . Just) (Grammar.separated (Grammar.word ", then ") g)
        ]

-- | Tokens created, which are then "it", "that token" or "them".
minting :: Grammar Effect -> Grammar Effect
minting =
  let get e = case e of
        Effect.Create c -> Create.slot c
        Effect.CreateCopy c -> CreateCopy.slot c
        _ -> Nothing
      set slot e = case e of
        Effect.Create c -> Effect.Create c {Create.slot = slot}
        Effect.CreateCopy c -> Effect.CreateCopy c {CreateCopy.slot = slot}
        _ -> e
      single e = case e of
        Effect.Create c -> Create.quantity c == Quantity.Literal 1 && Foldable.null (Create.also c)
        Effect.CreateCopy c -> CreateCopy.quantity c == Quantity.Literal 1
        _ -> True
   in filling "token" get set (\slot e s -> s {Scope.antecedent = [slot], Scope.called = [Text.pack "token"], Scope.gathered = Nothing, Scope.plural = not (single e)})

-- | "A token that's a copy of target artifact" (CR 707.2).
duplicate :: PlayerRef.PlayerRef -> Grammar Effect
duplicate who =
  let make ((tapped, attacking), r) =
        Effect.CreateCopy
          CreateCopy.MkCreateCopy
            { CreateCopy.quantity = CreateCopy.defaultQuantity,
              CreateCopy.original = CopyOriginal.OfObject r,
              CreateCopy.riders = EntryRiders.defaultValue {EntryRiders.tapped = tapped, EntryRiders.attacking = attacking},
              CreateCopy.slot = Nothing,
              CreateCopy.exceptions = [],
              CreateCopy.creator = who,
              CreateCopy.linked = False,
              CreateCopy.linkExiled = Nothing
            }
      match e = case e of
        Effect.CreateCopy c | CopyOriginal.OfObject r <- CreateCopy.original c -> Just ((EntryRiders.tapped (CreateCopy.riders c), EntryRiders.attacking (CreateCopy.riders c)), r)
        _ -> Nothing
      article = Grammar.choice [Grammar.exactly "a token that's a copy of " (TapState.Untapped, Nothing), Grammar.exactly "a tapped token that's a copy of " (TapState.Tapped, Nothing), Grammar.exactly "a tapped and attacking token that's a copy of " (TapState.Tapped, Just EntryAttack.Chosen)]
      original = Reference.inSlot (Reference.lastKnown (Grammar.choice [Reference.source, Grammar.admitting (\s slot -> Foldable.notElem slot (Scope.targeted s)) (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular]))
   in Grammar.embed make match (Grammar.both article original)

-- | "Starting with you, each player votes for time or knowledge" (CR 701.38a),
-- after which the words are votes.
vote :: Grammar Effect
vote =
  let letters =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.anything,
            Grammar.parse = \s t ->
              let (word, rest) = Text.span Char.isAlpha t
               in Attempt.at t (Monad.guard (not (Text.null word)) *> [(SlotName.MkSlotName word, s, rest)]),
            Grammar.render = \s slot -> [(SlotName.unwrap slot, s)]
          }
      make (a, b) = Effect.Vote Vote.MkVote {Vote.starter = Reference.you, Vote.choices = VoteChoices.Words (a :| [b]), Vote.secret = False, Vote.upToOne = False}
      match e = case e of
        Effect.Vote v | VoteChoices.Words (a :| [b]) <- Vote.choices v -> Just (a, b)
        _ -> Nothing
   in Reference.noting (\e s -> s {Scope.ballot = foldMap (\(a, b) -> [a, b]) (match e)}) . Reference.forgetting $
        Grammar.embed make match (Grammar.before "starting with you, each player votes for " (Grammar.both (Grammar.after letters " or ") letters))

-- | "Time gets more votes", "knowledge gets more votes or the vote is tied".
prevailing :: Grammar Condition.Type.Condition
prevailing =
  let votes = Quantity.InSlot
      more a b = Condition.Type.Compares (Compares.MkCompares (votes a) Comparison.AtLeast (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (votes b) (Quantity.Literal 1)))))
      tied a b = Condition.Type.Compares (Compares.MkCompares (votes a) Comparison.AtLeast (votes b))
      said a b = let name = Text.unpack (SlotName.unwrap a) in [Grammar.exactly (name <> " gets more votes") (more a b), Grammar.exactly (name <> " gets more votes or the vote is tied") (tied a b)]
      among s = case Scope.ballot s of
        [a, b] -> Grammar.choice (said a b <> said b a)
        _ -> Grammar.choice []
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (among s) s t, Grammar.render = \s c -> Grammar.render (among s) s c}

-- | Whom one of 'action''s effects is about.
actor :: Effect -> [PlayerRef.PlayerRef]
actor e = case e of
  Effect.Draw d -> [Draw.player d]
  Effect.Discard (Discard.Counted d) -> [CountedDiscard.player d]
  Effect.Discard (Discard.AnyNumber d) -> [AnyNumberDiscard.player d]
  Effect.Mill m -> [Mill.player m]
  Effect.Scry q -> [PlayerQuantity.player q]
  Effect.Surveil v -> [Surveil.player v]
  Effect.GainLife q -> [PlayerQuantity.player q]
  Effect.LoseLife l -> [LifeLoss.player l]
  Effect.LoseGame p -> [p]
  Effect.Discard (Discard.These d) | ObjectRef.RandomCard c <- TheseDiscard.cards d -> [RandomCard.player c]
  Effect.Search x -> [Search.searcher x]
  Effect.Create c -> [Create.creator c]
  Effect.CreateCopy c -> [CreateCopy.creator c]
  Effect.CreateEmblem c -> [if CreateEmblem.player c == PlayerRef.Relative PlayerRelation.You then Reference.you else CreateEmblem.player c]
  Effect.PlayerSacrifices c -> [case PlayerSacrifices.players c of PlayerRef.EachInSlot slot -> PlayerRef.InSlot slot; p -> p]
  Effect.GainPlayerCounters c -> [PlayerCounters.player c]
  Effect.BecomeMonarch c -> case Crowned.player c of
    MonarchTarget.InSlot slot -> [PlayerRef.InSlot slot]
    MonarchTarget.TheController -> [Reference.you]
    MonarchTarget.ControllerOfSource -> []
  Effect.ManifestDread m -> [ManifestDread.player m]
  Effect.Discover d -> [Discover.player d]
  Effect.Amass a -> [Amass.player a]
  Effect.TakeExtraTurn t -> [TakeExtraTurn.player t]
  Effect.Shuffle p -> [p]
  Effect.WinGame p -> [p]
  Effect.Reveal r -> atop (Reveal.ref r)
  Effect.MoveToZone m -> atop (MoveToZone.ref m)
  Effect.ShuffleIntoLibrary x -> Foldable.toList (ShuffleIntoLibrary.library x)
  Effect.Cloak x -> [Cloak.player x]
  _ -> []

-- | Whose the cards are.
atop :: ObjectRef.ObjectRef -> [PlayerRef.PlayerRef]
atop r = case r of
  ObjectRef.TopOfLibrary t -> [TopOfLibrary.player t]
  ObjectRef.TopOfLibraryUntil t -> [TopOfLibraryUntil.player t]
  ObjectRef.ChosenCardInHand c -> [ChosenCardInHand.player c]
  ObjectRef.EachCardInHiddenZone c -> case EachCardInHiddenZone.scope c of
    ZoneScope.InSlot slot -> [PlayerRef.InSlot slot]
    ZoneScope.Scoped (PlayerScope.Related relation) -> [PlayerRef.Relative relation]
    _ -> []
  _ -> []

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

-- | A cost a player may pay as this resolves, on whose payment or refusal the
-- clause depends (CR 118.12).
gate :: PlayerRef.PlayerRef -> PayBranch.PayBranch -> NonEmpty (Cost.Type.Cost Keyword.Keyword) -> PayGate.PayGate
gate payer branch costs =
  PayGate.MkPayGate
    { PayGate.payer = payer,
      PayGate.grouping = PayerGrouping.Severally,
      PayGate.cost = CostChoice.MkCostChoice costs,
      PayGate.basis = Nothing,
      PayGate.branch = branch,
      PayGate.obligation = PayObligation.Optional,
      PayGate.perEach = Nothing,
      -- An X no announcement gave is the payer's to choose (CR 107.3f).
      PayGate.x = Monad.guard (Foldable.any (Foldable.elem ManaSymbol.Variable . foldMap ManaCost.unwrap . Cost.Type.mana) costs) *> Just (GateX.Chosen Target.xSlot Nothing),
      PayGate.offeredAt = Nothing,
      PayGate.marks = Map.empty
    }

-- | How much a price paid as an ability resolves comes to (CR 118.12).
data Price
  = -- | It is paid once for each: "{1} for each card in your hand".
    PerEach Quantity.Quantity
  | -- | Its X is this (CR 107.3c): "{X}, where X is ~'s power".
    WhereX Quantity.Quantity
  deriving (Eq, Show)

-- | A clause whose X, where one was announced, is not the payer's to choose.
announcing :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
announcing g =
  let -- One the words define is that either way.
      settled c = c {Clause.payGate = fmap (\p -> case PayGate.x p of Just (GateX.Defined _) -> p; _ -> p {PayGate.x = Nothing}) (Clause.payGate c)}
      open c = c {Clause.payGate = fmap (\p -> if Maybe.isJust (PayGate.x p) then p else p {PayGate.x = PayGate.x (gate (PayGate.payer p) (PayGate.branch p) (CostChoice.unwrap (PayGate.cost p)))}) (Clause.payGate c)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(c, after, rest) -> (if Scope.announced s then settled c else c, after, rest)) (Grammar.parse g s t),
          Grammar.render = \s c ->
            if Scope.announced s
              then Monad.guard (settled c == c) *> Grammar.render g s (open c)
              else Grammar.render g s c
        }

-- | The clauses of one sentence or two, the first of them at the place given.
data Unit = MkUnit
  { -- | How many clauses it is.
    size :: Int,
    -- | Whether it is nothing but instructions, two of which are one clause.
    bare :: Bool,
    -- | Whether its words end the ability, their own period included.
    closing :: Bool,
    grammar :: Grammar [Clause.Clause Card.Card Ability]
  }

units :: Natural.Natural -> [Unit]
units place =
  let may = Optionality.Optional Reference.you MayPass.AllSeatsFirst
      effects = Foldable.toList . Clause.effects
      defining :: Grammar [Effect] -> Grammar [Effect]
      defining = Count.defining (SharedAmount.bind SharedAmount.counted) SharedAmount.unbind
      sentence = Reference.wanting . Grammar.distinct $ Grammar.choice [postponing (Grammar.choice [defining together, overall together]), Grammar.only (awaiting (Grammar.choice [told, optional]))]
      together =
        let chunks = Grammar.chunked (Grammar.choice [Grammar.word " and ", apart ", then ", Scope.rarely (apart ", and "), Scope.rarely (apart ", ")]) (instruction Stated)
         in chunks {Grammar.render = \s es -> Grammar.render chunks s es <> Grammar.render enumerated s es}
      -- "Each opponent loses 1 life, you gain 1 life, and you draw a card".
      enumerated = Grammar.partial (const Nothing) (\es -> Monad.guard (Foldable.length es == 3) *> Just (fmap pure es)) (Grammar.listed "and" (instruction Stated))
      sentences = Grammar.distinct $ inBreaths sentence (Grammar.sentenced (Grammar.choice (fmap apart [". ", ". then "])) sentence)
      -- "You may" governs what is joined to it, not the next sentence.
      offered = defining . Grammar.chunked (Grammar.choice (fmap Grammar.word [" and ", ", then "]))
      plain = Pile.settled (Grammar.embed (clause Optionality.Mandatory Nothing) (Just . effects) sentences)
      -- The pile of a branch, whose words go on for as long as they are of it.
      branching = Reference.noting (\_ s -> s {Scope.pile = fmap (\pile -> pile {Scope.contingent = True}) (Scope.pile s)}) sentences
      optional = Grammar.admitting (const (not . recounting)) (Pile.continued (continued sentence offering))
      -- Whether an optional clause draws as many as it did something to, which the
      -- offer could not judge (CR 121.2b).
      recounting c =
        let tallied_ e = case e of
              Effect.Discard (Discard.AnyNumber d) -> foldMap (\slot -> [Quantity.BoundCount slot]) (AnyNumberDiscard.discarded d)
              Effect.Sacrifice x -> foldMap (\slot -> [Quantity.InSlot slot]) (SacrificeEffect.sacrificed x)
              _ -> []
            drawn e = case e of
              Effect.Draw d -> [Draw.quantity d]
              _ -> []
         in Foldable.any (\q -> Foldable.elem q (Foldable.concatMap tallied_ (effects c))) (Foldable.concatMap drawn (effects c))
      offering = Grammar.embed (clause may Nothing) (Just . effects) (Grammar.choice [Grammar.before "you may " (offered (instruction Offered)), Grammar.before "you may have " (offered (instruction Had))])
      -- "Its controller may search their library ...", "each opponent may ...", of
      -- whom those who do are then the ones instructed.
      permitted =
        Grammar.partial
          (\(who, es) -> Just (clause (Optionality.Optional who MayPass.AllSeatsFirst) Nothing es))
          (\c -> case Clause.optionality c of Optionality.Optional who MayPass.AllSeatsFirst | who /= Reference.you, c == clause (Clause.optionality c) Nothing (effects c) -> Just (who, effects c); _ -> Nothing)
          (Grammar.depending (Grammar.after Reference.player " may ") (\(who, _) -> [who]) (\who -> Grammar.partial (Just . (,) who) (\(p, es) -> Monad.guard (p == who) *> Just es) (granted who)))
      granted who = case who of
        PlayerRef.InSlot _ -> performed Bare who
        PlayerRef.HolderOfBound {} -> performed Bare who
        _ -> Grammar.only (searched Bare (PlayerRef.EachInSlot Target.mayersSlot))
      following = Grammar.embed (clause Optionality.Mandatory (Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex place :| [])))) (Just . effects) (Grammar.before ". if you do, " branching)
      paying branch (payer, cs) es = (clause Optionality.Mandatory Nothing es) {Clause.payGate = Just (gate payer branch cs)}
      paid c = fmap (\g -> ((PayGate.payer g, CostChoice.unwrap (PayGate.cost g)), effects c)) (Clause.payGate c)
      youSlot = PlayerRef.InSlot Target.youSlot
      yours = Grammar.partial (Just . (,) youSlot) (\(p, cs) -> Monad.guard (p == youSlot) *> Just cs)
      -- "If it's a land card, you may ...", which governs its own sentence alone.
      asking :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
      asking g = Grammar.partial (\(c, x) -> Monad.guard (Maybe.isNothing (Clause.condition x)) *> Just x {Clause.condition = Just c}) (\x -> fmap (\c -> (c, x {Clause.condition = Nothing})) (Clause.condition x)) (Grammar.both (Grammar.before "if " (Grammar.after (Grammar.choice [Pile.condition, prevailing, harmed, general]) ", ")) g)
      -- Of a triggered ability's first words it would be its own (CR 603.4).
      general = Grammar.admitting (\s _ -> place > 0 || not (Scope.permanent s)) (Reference.sourceAlone Condition.resolving)
      told = continued sentence (Grammar.embed (clause Optionality.Mandatory Nothing) (Just . effects) sentence)
      -- "If it's a land card, put it onto the battlefield. Otherwise, put it into
      -- your hand", which is asked of the card where it was.
      parting =
        let governed = Grammar.choice [told, optional]
            asked c x = x {Clause.condition = c}
            -- One you may decline is otherwise done too (Fecund Greenshell's
            -- ruling), which no opposite of the condition says.
            told_ x = Clause.optionality x == Optionality.Mandatory
            free x = Maybe.isNothing (Clause.condition x)
            -- Nothing after says "it" of a card that went one way or the other.
            alone slot x = case effects x of
              [e] -> x {Clause.effects = Seq.singleton (Pile.becoming slot e)}
              _ -> x
            -- Another instruction is one for a library with no card in it too
            -- (docs/decisions/whether-enduring-renewal-draws-when-it-reveals-nothing.md).
            moving_ x = Foldable.all (\e -> case e of Effect.MoveToZone m | ObjectRef.InSlot slot <- MoveToZone.ref m -> Foldable.elem slot [Pile.lookedSlot, Pile.shownSlot, Pile.exiledSlot]; _ -> False) (effects x)
         in Grammar.partial
              (\(c, (x, y)) -> Monad.guard (free x && told_ x && free y && moving_ y) *> fmap (\d -> [asked (Just c) (alone Nothing x), asked (Just d) (alone Nothing y)]) (Pile.opposite c))
              (\cs -> case cs of [x, y] | Just c <- Clause.condition x, Just d <- Clause.condition y, Pile.opposite c == Just d, moving_ y, told_ x -> Just (c, (asked Nothing (alone (Just Pile.putSlot) x), asked Nothing (alone (Just Pile.putSlot) y))); _ -> Nothing)
              (Grammar.both (Grammar.before "if " (Grammar.after Pile.condition ", ")) (Pile.either_ governed ". otherwise, " governed))
      -- "You may cast that card without paying its mana cost. If you don't, ..."
      spurned = Grammar.embed (clause Optionality.Mandatory Nothing . pure) (\c -> case effects c of [e] -> Just e; _ -> Nothing) (Grammar.before "you may " Pile.casting)
      -- "You may play the exiled card without paying its mana cost if ..."
      provided = Grammar.partial (\(c, x) -> Just c {Clause.condition = Just x}) (\c -> fmap ((,) c {Clause.condition = Nothing}) (Clause.condition c)) (Grammar.both spurned (Grammar.before " if " (Reference.sourceAlone Condition.resolving)))
      declined =
        Grammar.embed (clause Optionality.Mandatory (Just (IfTaken.NoneTaken (ClauseIndex.MkClauseIndex place :| [])))) (Just . effects) $
          Grammar.before ". if you don't" (Grammar.choice [Grammar.before ", " sentences, Scope.rarely (Grammar.before " cast it, " sentences), Scope.rarely (Grammar.before " cast that card, " sentences), Scope.rarely (Grammar.before " cast that card this way, " sentences)])
      -- What revealing the card is followed by, since nothing stops a reveal.
      revealed = Reference.laxly (Grammar.partial (\(a, b) -> Just a {Clause.effects = Clause.effects a <> Clause.effects b}) (const Nothing) (Grammar.both (Grammar.choice [asking optional, optional]) following))
      -- What else is said of a card there is only then.
      conditioned = Reference.laxly (asking (Grammar.admitting (const ((> 1) . Foldable.length . Clause.effects)) plain))
      -- What you may do and then act on having done is a cost (CR 118.12), which
      -- the pool writes either way, but for these.
      instructed c = case c of
        CostComponent.Forage _ -> True
        CostComponent.MoveThisFrom _ -> True
        CostComponent.ReturnPermanents _ -> True
        CostComponent.RevealCardsFromHand _ -> True
        _ -> False
      gated = Reference.noting (\_ s -> s {Scope.lent = Maybe.isJust (Scope.pile s)}) (whenPaid (Grammar.before ". if you do, " branching))
      settled = Reference.noting (\_ s -> s {Scope.lent = False})
      whenPaid g = announcing (Grammar.embed (uncurry (paying (PayBranch.IfPaid Nothing))) paid (Grammar.both payable g))
      payable = Reference.noting (spending . snd) . yours . Grammar.before "you may " . Grammar.admitting (const (not . Foldable.any (Foldable.any instructed . Cost.Type.components))) $ Syntax.Cost.options Syntax.Cost.Base
      -- What a price is on is not what was done first: "put a +1/+1 counter on ~,
      -- then sacrifice ~ unless you pay {1}".
      priceable = defining (Grammar.chunked (Grammar.word " and ") (instruction Stated))
      first = Grammar.embed (clause Optionality.Mandatory Nothing) (Just . effects) (Grammar.chunked (Grammar.word " and ") (instruction Stated))
      -- "[Instructions] unless [a player] [pays]" (CR 118.12a).
      unless =
        Grammar.mentioning " unless " . announcing $
          Grammar.embed
            (\(es, (costs, price)) -> pricing price (paying PayBranch.IfNotPaid costs es))
            (\c -> fmap (\(costs, es) -> (es, (costs, priceOf c))) (paid c))
            (Grammar.both priceable (Grammar.before " unless " (priced (Grammar.choice [yours (Grammar.before "you " (Syntax.Cost.options Syntax.Cost.Base)), Grammar.both (Grammar.after Reference.player " ") (Syntax.Cost.options Syntax.Cost.Third), Grammar.both Reference.severally (Syntax.Cost.options Syntax.Cost.Plural)]))))
      -- "Defending player may pay {4}. If that player doesn't, ...".
      refused =
        announcing $
          Grammar.embed
            (uncurry (paying PayBranch.IfNotPaid))
            paid
            ( Grammar.choice
                [ Grammar.both (Grammar.both (Grammar.after Reference.player " may ") (Syntax.Cost.options Syntax.Cost.Base)) (Grammar.choice [Grammar.before ". if that player doesn't, " sentences, Grammar.before ". if they don't, " sentences]),
                  Grammar.both (yours (Grammar.before "you may " (Syntax.Cost.options Syntax.Cost.Base))) (Grammar.before ". if you don't, " sentences)
                ]
            )
      -- "Monstrosity N" (CR 701.37a), whose X other abilities may read (CR 701.37c).
      monstrous n =
        (clause Optionality.Mandatory Nothing [growing n Target.selfSlot, Effect.Designate Designate.MkDesignate {Designate.designation = Designation.Monstrous, Designate.slot = Target.selfSlot, Designate.value = case n of Quantity.Literal _ -> Nothing; _ -> Just n}])
          { Clause.condition = Just (Condition.compares (Quantity.HasDesignation Designation.Monstrous) Comparison.Exactly 0)
          }
      monstrosity = Grammar.embed monstrous (\c -> case effects c of Effect.PutCounters p : _ -> Just (PutCounters.quantity p); _ -> Nothing) (Grammar.before "monstrosity " Number.amount)
      -- CR 603.12: a payment creates the ability, whose words are the rest.
      reflexive = whenPaid (Grammar.only (Grammar.embed Reflexive.arm Reflexive.payload (Grammar.before ". when you do, " (separately modal))))
      -- "{1} for each card in your hand", "{X}, where X is ~'s power".
      priced :: Grammar (PlayerRef.PlayerRef, NonEmpty (Cost.Type.Cost Keyword.Keyword)) -> Grammar ((PlayerRef.PlayerRef, NonEmpty (Cost.Type.Cost Keyword.Keyword)), Maybe Price)
      priced g =
        Grammar.choice
          [ Grammar.partial (\c -> Just (c, Nothing)) (\(c, p) -> Monad.guard (Maybe.isNothing p) *> Just c) g,
            Grammar.partial (\(c, q) -> Monad.guard (not (varying c)) *> Just (c, Just (PerEach q))) (\(c, p) -> case p of Just (PerEach q) -> Just (c, q); _ -> Nothing) (Grammar.both g (Grammar.before " for each " (Count.counting Oracle.Filter.Singular))),
            -- "{2} plus an additional {2} for each card named ~ in each graveyard".
            Grammar.partial
              (\((c, m), q) -> Monad.guard (fmap Cost.Type.mana (NonEmpty.toList (snd c)) == [Just m]) *> Just (c, Just (PerEach (oneMore q))))
              (\(c, p) -> case p of Just (PerEach (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 1) q)))) | [Just m] <- fmap Cost.Type.mana (NonEmpty.toList (snd c)) -> Just ((c, m), q); _ -> Nothing)
              (Grammar.both (Grammar.both g (Grammar.before " plus an additional " Syntax.Cost.mana)) (Grammar.before " for each " (Count.counting Oracle.Filter.Singular))),
            Grammar.partial (\(c, q) -> Monad.guard (varying c) *> Just (c, Just (WhereX q))) (\(c, p) -> case p of Just (WhereX q) -> Just (c, q); _ -> Nothing) (Grammar.both g (Grammar.before ", where X is " Count.amount))
          ]
      oneMore q = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal 1) q))
      varying (p, cs) = Maybe.isJust (PayGate.x (gate p PayBranch.IfNotPaid cs))
      pricing price c = case price of
        Nothing -> c
        Just (PerEach q) -> c {Clause.payGate = fmap (\p -> p {PayGate.perEach = Just (Count.owned q)}) (Clause.payGate c)}
        Just (WhereX q) -> c {Clause.payGate = fmap (\p -> p {PayGate.x = Just (GateX.Defined (Count.sourced q))}) (Clause.payGate c)}
      priceOf c = do
        p <- Clause.payGate c
        case (PayGate.perEach p, PayGate.x p) of
          (Just q, _) -> Just (PerEach (Count.unsourced q))
          (_, Just (GateX.Defined q)) -> Just (WhereX (Count.unsourced q))
          _ -> Nothing
      -- Told first, since the clause before it has every wording it always has.
      priceLast = Grammar.partial Just (Monad.mfilter (\cs -> fmap (Maybe.isJust . Clause.payGate) cs == [False, True]) . Just)
      two g h = Grammar.partial (\(a, b) -> Just [a, b]) (\cs -> case cs of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both g h)
   in [ MkUnit {size = 1, bare = True, closing = False, grammar = Grammar.admitting (\s _ -> not (Scope.lent s)) (Grammar.only plain)},
        MkUnit {size = 1, bare = False, closing = False, grammar = settled (Grammar.only optional)},
        MkUnit {size = 1, bare = False, closing = False, grammar = settled (Grammar.only permitted)},
        MkUnit {size = 2, bare = False, closing = False, grammar = Grammar.MkGrammar {Grammar.opens = Grammar.opens (two optional following), Grammar.parse = \s t -> Monad.guard (Scope.lax s || Foldable.null (Attempt.readings (Grammar.parse gated s t))) *> Grammar.parse (two optional following) s t, Grammar.render = Grammar.render (two optional following)}},
        MkUnit {size = 1, bare = False, closing = False, grammar = settled (Grammar.only (Grammar.choice [asking told, asking optional, revealed, conditioned, provided]))},
        MkUnit {size = 2, bare = False, closing = False, grammar = settled (two (asking optional) following)},
        MkUnit {size = 2, bare = False, closing = False, grammar = settled parting},
        MkUnit {size = 2, bare = False, closing = False, grammar = settled (two spurned declined)},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only gated},
        MkUnit {size = 1, bare = False, closing = True, grammar = Grammar.only reflexive},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only unless},
        MkUnit {size = 2, bare = False, closing = False, grammar = Grammar.mentioning " unless " . priceLast $ two first (Grammar.before ", then " unless)},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only refused},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only monstrosity}
      ]

-- | Sentences written first with what Oracle text says in one breath in one:
-- changes to the same thing, a loss of life and then a gain, a draw and then a
-- discard.
inBreaths :: Grammar [Effect] -> Grammar [Effect] -> Grammar [Effect]
inBreaths sentence g =
  let joined a b = case (a, b) of
        (Effect.ModifyTarget x, Effect.ModifyTarget y) -> ModifyTarget.ref x == ModifyTarget.ref y
        (Effect.LoseLife _, Effect.GainLife _) -> True
        (Effect.Draw d, Effect.Discard (Discard.Counted c)) -> Draw.player d == CountedDiscard.player c
        _ -> False
      breath e said = case said of
        (next : more) : others | joined e next -> (e : next : more) : others
        _ -> [e] : said
      spoken s groups = case groups of
        [] -> []
        [es] -> Grammar.render sentence s es
        es : rest -> do
          (t1, s1) <- Grammar.render sentence s es
          (t2, s2) <- Grammar.render (apart ". ") s1 ()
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
              Monad.guard (Foldable.length es == 1 && Scope.slots after == Scope.slots s && Scope.filled after == Scope.filled s)
              ((onset, condition), final, end) <- Grammar.parse moment after rest
              pure ([Reflexive.delay onset condition (whole es)], final, end),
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

-- | "At the beginning of the next end step, return that card to the battlefield":
-- a delayed ability of one sentence (CR 603.7), whose targets are its own.
awaiting :: Grammar (Clause.Clause Card.Card Ability) -> Grammar Effect
awaiting g =
  let one = Grammar.partial (Just . pure) (\cs -> case cs of [c] -> Just c; _ -> Nothing) g
      whole x = payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory [x]
      single m = case Foldable.toList (Modal.modes m) of
        [x] | m == whole x -> Just x
        _ -> Nothing
      -- What is named only then is not named after it.
      restored s after = s {Scope.supply = Scope.supply after, Scope.unread = Scope.unread after, Scope.filled = Scope.filled after}
      apart_ = Grammar.MkGrammar {Grammar.opens = Grammar.opens (moded one), Grammar.parse = \s t -> fmap (\(x, after, rest) -> (x, restored s after, rest)) (Grammar.parse (moded one) s t), Grammar.render = \s x -> fmap (fmap (const s)) (Grammar.render (moded one) s x)}
   in Grammar.partial (\((onset, condition), x) -> Just (Reflexive.delay onset condition (whole x))) (Reflexive.delayed Monad.>=> traverse single) (Grammar.both Time.then_ apart_)

-- | A clause and the sentences after it that speak of what it filled a slot
-- with, which are a part of it: "you may return target creature card from your
-- graveyard to the battlefield. That creature gains haste".
continued :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
continued sentence g =
  let new s after = Set.difference (Scope.unread after) (Scope.unread s)
      also c es = c {Clause.effects = Clause.effects c <> Seq.fromList es}
      next = Grammar.both (Grammar.choice (fmap apart [". ", ". then "])) sentence
      -- Each sentence speaks of one of them.
      spoken slots after = after {Scope.unread = Set.union slots (Scope.unread after)}
      heard slots after = not (Set.isSubsetOf slots (Scope.unread after))
      done slots left after = after {Scope.unread = Set.union left (Set.difference (Scope.unread after) slots)}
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
            let slots = Set.difference (Scope.filled after) (Scope.filled s)
            if Foldable.null more
              then [now]
              else do
                Monad.guard (not (Set.null slots))
                (_, (t, final)) <- rendering slots slots now more
                [(t, final)]
        }

-- | Words that name nothing for the words after them but what was named before
-- them, and that leave nothing they filled a slot with unspoken of.
sealing :: Grammar a -> Grammar a
sealing g =
  let forgotten s after =
        let new = Set.difference (Scope.filled after) (Scope.filled s)
         in after {Scope.antecedent = filter (\slot -> Set.notMember slot new) (Scope.antecedent after), Scope.exiled = Monad.mfilter (\(slot, _) -> Set.notMember slot new) (Scope.exiled after)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, forgotten s after, rest)) (Monad.mfilter (\(_, after, _) -> Set.isSubsetOf (Scope.unread after) (Scope.unread s)) (Grammar.parse g s t)),
          Grammar.render = \s a -> fmap (fmap (forgotten s)) (Grammar.render g s a)
        }

-- | "For each creature you control, create a 1/1 white Soldier creature token and
-- you gain 1 life": each instruction as many times over as there are, where "it"
-- would be one of them.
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
      amount = Const.getConst . SharedAmount.amounts (Const.Const . pure)
      unnamed s = s {Scope.antecedent = [], Scope.befallen = [], Scope.gathered = Nothing}
      body = g {Grammar.parse = Grammar.parse g . unnamed, Grammar.render = Grammar.render g . unnamed}
   in Grammar.partial make (\es -> Monad.mfilter ((== Just es) . make) (match es)) (Grammar.both (Grammar.before "for each " (Grammar.choice [Grammar.after (Count.counting Oracle.Filter.Singular) ", ", Grammar.exactly "opponent, " Count.opponents])) body)

-- | An instruction so many times over, where that is one instruction of as much.
-- Damage dealt so many times is not.
scale :: Quantity.Quantity -> Effect -> Maybe Effect
scale q e =
  let times n = case n of
        Quantity.Literal 1 -> Just q
        Quantity.Literal k | k > 1 -> Just (Count.times k q)
        _ -> Nothing
   in Monad.guard (scalable e) *> SharedAmount.amounts times e

unscale :: Quantity.Quantity -> Effect -> Maybe Effect
unscale q e =
  let once n = case n of
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal k) m)) | m == q -> Just (Quantity.Literal k)
        _ -> Monad.guard (n == q) *> Just (Quantity.Literal 1)
   in Monad.guard (scalable e) *> SharedAmount.amounts once e

scalable :: Effect -> Bool
scalable e = case e of
  Effect.AddMana _ -> True
  Effect.Create c -> Foldable.null (Create.also c)
  Effect.Draw _ -> True
  Effect.GainLife _ -> True
  Effect.PutCounters p -> Foldable.null (PutCounters.also p)
  _ -> False

-- | What a cost paid as an ability resolves has named after it: the one creature
-- sacrificed is "that creature", and nothing else is.
spending :: NonEmpty (Cost.Type.Cost Keyword.Keyword) -> Scope.Scope -> Scope.Scope
spending costs s = case costs of
  cost :| []
    | nouns@(_ : _) <- Syntax.Cost.victims (Cost.Type.components cost) ->
        let sacrificed = s {Scope.victim = nouns}
         in if Foldable.elem (Text.pack "creature") nouns
              then sacrificed {Scope.antecedent = filter (== Target.selfSlot) (Scope.antecedent s), Scope.befallen = [Target.sacrificedSlot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False, Scope.joint = []}
              else sacrificed
  _ -> s

-- | Another ability's words, whose target slots are its own.
separately :: Grammar a -> Grammar a
separately g =
  let kept s after = after {Scope.slots = Scope.slots s}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, kept s after, rest)) (Grammar.parse g s t),
          Grammar.render = \s a -> fmap (fmap (kept s)) (Grammar.render g s a)
        }

-- | A mode's clauses and the period closing them (CR 608.2c).
clauses :: Grammar [Clause.Clause Card.Card Ability]
clauses =
  let from place afterBare = Grammar.choice (fmap (unit place) (filter (\u -> not (afterBare && bare u)) (units place)))
      -- What one clause may or may not have done, no other may speak of.
      sealed u = if bare u then grammar u else sealing (grammar u)
      unit place u =
        Grammar.distinct $
          if closing u
            then sealed u
            else
              Grammar.partial
                (Just . uncurry (<>))
                (\cs -> Monad.guard (Foldable.length cs >= size u) *> Just (splitAt (size u) cs))
                (Grammar.both (sealed u) (more (place + Int.toNaturalSaturating (size u)) (bare u)))
      more place afterBare =
        Grammar.choice
          [ Grammar.exactly "." [],
            Grammar.partial (Just . snd) (\cs -> Monad.guard (not (Foldable.null cs)) *> Just ((), cs)) (Grammar.both (Grammar.choice (fmap apart [". ", ". then "])) (from place afterBare)),
            -- "Scry 3, then you may reveal the top card of your library".
            Scope.rarely (Grammar.partial (Just . snd) (\cs -> Monad.guard (not (Foldable.null cs)) *> Just ((), cs)) (Grammar.both (apart ", then ") (Grammar.ahead "you may " (from place afterBare))))
          ]
   in harming (from 0 False)

-- | A payload (CR 700.2): instructions, or a choice among modes.
modal :: Grammar (Modal.Modal Card.Card Ability)
modal =
  let one = Grammar.partial (Just . payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory . pure) (\m -> case Foldable.toList (Modal.modes m) of [x] | m == payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory [x] -> Just x; _ -> Nothing) mode
   in Grammar.choice [one, chosen]

payload :: ModeSelection.ModeSelection -> ModeMemory.ModeMemory -> [Mode.Mode Card.Card Ability] -> Modal.Modal Card.Card Ability
payload selection memory modes = Modal.MkModal {Modal.modes = Seq.fromList modes, Modal.selection = selection, Modal.memory = memory, Modal.shared = Seq.empty}

-- | A mode, whose target slots are the ones its words announce, from first word
-- to the period ending it.
mode :: Grammar (Mode.Mode Card.Card Ability)
mode = moded (Grammar.choice [clauses, choosing clauses])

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

-- | "Choose target creature." and what is done with it, where nothing done with
-- it says "target creature" itself, unless the text wanted is so.
choosing :: Grammar a -> Grammar a
choosing g =
  let target = Grammar.before "choose " (Grammar.after (Grammar.choice [Reference.targetPermanent Oracle.Filter.Singular, Reference.targetCardFrom PlayerRelation.You Nothing " in your graveyard" Oracle.Filter.Singular]) ". ")
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens target,
          Grammar.parse = \s t -> do
            (_, after, rest) <- Grammar.parse target s t
            Grammar.parse g after rest,
          Grammar.render = \s a -> do
            Monad.guard (Maybe.isJust (Scope.wanted s) || not (Foldable.any (Map.null . Scope.slots . snd) (Grammar.render g s a)))
            slot <- Map.keys (Scope.slots s)
            (t1, s1) <- Grammar.render target s slot
            (t2, s2) <- Grammar.render g s1 a
            pure (t1 <> t2, s2)
        }

-- | What an activated ability does, whose "add {G} or {W}" is a mode for each.
activated :: Grammar (Modal.Modal Card.Card Ability)
activated =
  let either_ = Grammar.choice [ofMana, modal]
   in either_ {Grammar.render = \s m -> let ofOne = Grammar.render ofMana s m in if Foldable.null ofOne then Grammar.render modal s m else ofOne}

-- | "Add {G} or {W}. ~ deals 1 damage to you.": a mode for each kind of mana,
-- alike in all else.
ofMana :: Grammar (Modal.Modal Card.Card Ability)
ofMana =
  let whole = payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory
      parsing s t = do
        Monad.guard (Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) ["} or {", "}, or {", "} or x {", "} or one mana of the chosen color"])
        n <- Attempt.each [2 .. 5]
        let reading i = Grammar.parse mode s {Scope.picked = Just (i, n)} t
        (first, after, rest) <- reading 0
        others <- traverse (Attempt.among (take 1 . Foldable.concatMap (\(m, _, end) -> Monad.guard (end == rest) *> [m])) . reading) [1 .. n - 1]
        pure (whole (first : others), after {Scope.picked = Nothing}, rest)
      kinds m = foldMap (takeWhile (not . Foldable.null) . fmap symbolOf . Foldable.toList . Clause.effects) (take 1 (Foldable.toList (Mode.clauses m)))
      symbolOf e = case e of
        Effect.AddMana a | offerable (ManaAddition.production a) -> [ManaAddition.production a]
        _ -> []
      offerable p = case p of
        ManaProduction.OfType _ -> True
        _ -> p == ManaProduction.Chosen
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = parsing,
          Grammar.render = \s m -> do
            let modes = Foldable.toList (Modal.modes m)
            Monad.guard (Foldable.length modes > 1 && m == whole modes)
            (t, after) <- foldMap (Grammar.render mode s {Scope.offered = fmap (Foldable.concat . kinds) modes}) (take 1 modes)
            -- Only the first mode is written, so the rest must be read out of it.
            Monad.guard (Foldable.any (\(read_, _, rest) -> read_ == m && Text.null rest) (Attempt.readings (parsing s (Text.toLower t))))
            pure (t, after {Scope.offered = []})
        }

-- | "Choose one --" and the modes, each after its bullet (CR 700.2).
chosen :: Grammar (Modal.Modal Card.Card Ability)
chosen =
  let dash t = Text.pack (t <> " \8212 ")
      -- CR 700.2d.
      repeating t = Text.pack (t <> ". you may choose the same mode more than once. ")
      exactly n = const (Just (ModeSelection.ChooseExactly n))
      between n = Just (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 n))
      headers =
        [ (dash "choose one", ModeMemory.NoMemory, exactly 1),
          (dash "choose two", ModeMemory.NoMemory, exactly 2),
          (dash "choose three", ModeMemory.NoMemory, exactly 3),
          (repeating "choose two", ModeMemory.NoMemory, const (Just (ModeSelection.ChooseExactlyWithRepeats (Quantity.Literal 2)))),
          (repeating "choose three", ModeMemory.NoMemory, const (Just (ModeSelection.ChooseExactlyWithRepeats (Quantity.Literal 3)))),
          (dash "choose one or both", ModeMemory.NoMemory, \n -> if n == 2 then between 2 else Nothing),
          (dash "choose one or more", ModeMemory.NoMemory, \n -> if n > 2 then between n else Nothing),
          (dash "choose one that hasn't been chosen", ModeMemory.ObjectLifetime, exactly 1),
          (dash "choose one that hasn't been chosen this turn", ModeMemory.ThisTurn, exactly 1)
        ]
      -- Each mode is said of what the event named.
      among s =
        let restored after = s {Scope.supply = Scope.supply after}
         in \t -> do
              rest <- Attempt.strip (Text.pack "\8226 ") t
              (m, after, end) <- Grammar.parse mode s rest
              case Text.stripPrefix (Text.pack " ") end of
                Just next | Text.isPrefixOf (Text.pack "\8226 ") next -> fmap (\(ms, final, last_) -> (m : ms, final, last_)) (among (restored after) next)
                _ -> pure ([m], restored after, end)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> do
            (header, memory, select) <- Attempt.each headers
            rest <- Attempt.strip header t
            (modes, after, end) <- among s rest
            selection <- foldMap pure (select (List.genericLength modes))
            pure (payload selection memory modes, after, end),
          Grammar.render = \s m -> do
            let modes = Foldable.toList (Modal.modes m)
            (header, memory, select) <- headers
            selection <- foldMap pure (select (List.genericLength modes))
            Monad.guard (Foldable.length modes > 1 && m == payload selection memory modes)
            -- Some wordings of each, the shortest, fewer the more modes there are
            -- to combine.
            let few :: Int
                few = case Foldable.length modes of
                  2 -> 24
                  3 -> 6
                  4 -> 6
                  _ -> 1
            ts <- traverse (take few . List.sortOn Text.length . ListUtils.nubOrd . take 1024 . fmap fst . Grammar.render mode s) modes
            pure (header <> Text.unwords (fmap (Text.pack "\8226 " <>) ts), s)
        }
