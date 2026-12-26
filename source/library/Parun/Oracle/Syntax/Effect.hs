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
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Chance as Chance
import qualified Parun.Oracle.Syntax.Choosing as Choosing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Doubling as Doubling
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Hand as Hand
import qualified Parun.Oracle.Syntax.Library as Library
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Prevention as Prevention
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Replacement as Replacement
import qualified Parun.Oracle.Syntax.Return as Return
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Spending as Spending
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
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChooseQuality as ChooseQuality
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
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSlots as ControlSlots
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
import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounteredEnd as CounteredEnd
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
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.GainControl as GainControl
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
import qualified Parun.Types.ManaSpending as ManaSpending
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
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PermissionVerb as PermissionVerb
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
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.QualityChooser as QualityChooser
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
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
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
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.WaiveRule as WaiveRule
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
  let commands = [Grammar.only (Grammar.choice [Doubling.doubling, Doubling.exchange, exiling (Grammar.choice [move, Return.move (if mood == Offered then Pile.Offered else Pile.Told)]), status, stack, special, counters, distributed, uncounting, exchanged, switched, Pile.look, Library.returned, Hand.choose (mood == Offered), Choosing.choose, Chance.taken]), Hand.purge, Grammar.only Choosing.mana, untapping, mana, repeated, Prevention.prevention rider]
      statements = [Grammar.only (Doubling.totalling (mood == Had)), Grammar.only (damage mood), Grammar.only (acts mood), Grammar.only (if mood == Had then Grammar.choice [] else Library.owners), change mood, altered mood, players mood]
   in -- A pile's words come first below, a card in a library not being returned.
      Grammar.distinct . Reference.wanting . Reference.noting (\es s -> s {Scope.trailing = Foldable.all modifying es}) . Grammar.choice $ case mood of
        Stated -> Grammar.only (Replacement.lasting instructing) : Grammar.only (Grammar.choice [unprevented, shieldless, prohibited, harmless, unblockable, undefending, harmless, castFree, elided, Grammar.exactly "the Ring tempts you" Effect.TemptWithTheRing, vote, severally, Doubling.mutual, Pile.turned, Pile.permitted, Grammar.before "you may " Pile.casting, Choosing.retype, Hand.either_, exiling (Return.move Pile.Allowed)]) : struck : allowed : regranting : licid : surrendered : fmap Pile.instruction [Pile.Told, Pile.Allowed] <> statements <> commands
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
   in -- "That creature" after it is not whatever else was dealt damage.
      Reference.forgetting $ Grammar.partial (\(f, es) -> traverse (turned one (every f)) es) match (Grammar.both (Grammar.before "if " (Grammar.after (Syntax.Cost.articled Noun.Permanent) " is dealt damage this way, ")) (it (instruction Stated)))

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
   in Grammar.choice [unblocked slot "can't be blocked", undefended slot "can attack this turn as though it didn't have defender", dealing (Grammar.after slot "deals ")]

-- | "~ deals 2 damage to any target", "it deals 1 damage to each creature and
-- each player", "target creature you control deals damage equal to its power to
-- another target creature" (CR 120).
damage :: Mood -> Grammar Effect
damage mood =
  let verb = if mood == Had then " deal " else " deals "
      -- "It" stays what it was: "~ deals 2 damage to it".
      named = Reference.noting (\_ s -> s {Scope.spoken = True}) (Grammar.exactly Reference.self Target.selfSlot)
      it = Grammar.choice [Grammar.admitting (\s _ -> Scope.spoken s) (Grammar.exactly "it" Target.selfSlot), Grammar.admitting (\s _ -> not (Scope.spoken s)) (Reference.lastKnown (Reference.pronoun "it"))]
      dealers = Grammar.choice [Reference.again named it, Reference.granting, Reference.lastKnown Reference.that, banished False ["that card"], Reference.targetPermanent Oracle.Filter.Singular]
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
      -- The card the source became as it died, which its name then means (CR
      -- 400.7).
      fallen = Grammar.admitting (\s _ -> Scope.departed s == Just Target.selfSlot) (Grammar.exactly Reference.self (ObjectRef.InSlot Target.becameSlot))
      -- An Aura another player owns went to their graveyard.
      interred = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = Target.becameSlot, EachCardFromAmong.filter = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)}
      buried = Grammar.choice [Grammar.embed (const interred) (const (Just Target.becameSlot)) Reference.remains, Grammar.admitting (\s r -> not (Reference.widowed s) && (r == ObjectRef.InSlot Target.selfSlot || Foldable.elem Target.selfSlot (Scope.antecedent s))) named]
      -- "That player" after it, its owner.
      owned e s = case e of
        Effect.MoveToZone m | ObjectRef.InSlot slot <- MoveToZone.ref m -> s {Scope.whom = Just (PlayerRef.HolderOfBound Holder.Owner Hop.Itself slot)}
        _ -> s
      -- The card the source became once it has left (CR 400.7).
      gone s = Scope.departed s == Just Target.selfSlot
      became = Grammar.admitting (\s _ -> gone s) (Grammar.exactly Reference.self Target.becameSlot)
      -- An Aura leaves as its host does.
      itself = Grammar.admitting (\s _ -> Scope.permanent s && not (gone s) && not (Reference.widowed s) && not (Set.member (Filter.HasSubtype Subtype.Aura) (Scope.kinds s) && Foldable.null (Scope.host s))) Reference.source
      one = Reference.inSlot (Grammar.choice [Reference.remains, became, Reference.again itself (Reference.pronoun "it"), Grammar.admitting (\s _ -> Maybe.isJust (Scope.departed s)) (Reference.pronoun "that card"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])
      those = Grammar.choice [Reference.pronouns "them", Reference.pronouns "those creatures", Reference.thoseTokens]
      many = Grammar.choice [Reference.targetsJoined, Reference.inSlot (Grammar.choice [Reference.targetPermanent Oracle.Filter.Plural, those]), Reference.every "all " Oracle.Filter.Plural]
   in Grammar.choice
        [ destroy Regenerability.Regenerable (Grammar.before "destroy " Reference.objects),
          destroy Regenerability.CantBeRegenerated (unregenerated Reference.object ["it", "that creature"]),
          destroy Regenerability.CantBeRegenerated (unregenerated (Grammar.choice [Reference.every "all " Oracle.Filter.Plural, Reference.every "each " Oracle.Filter.Singular]) ["they", "those creatures"]),
          Reference.preferring (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.exactly ("exile " <> Reference.self) Effect.ExileThisSpell)) (put Zone.Exile (Grammar.before "exile " (Reference.preferring fallen Reference.objects))),
          Grammar.embed detaining (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.admitting (\s _ -> Scope.permanent s) (between "exile " Reference.objects (" until " <> Reference.self <> " leaves the battlefield"))),
          returning,
          Reference.noting owned (put Zone.Hand (between "return " (Grammar.choice [one, Reference.jointly, Reference.hosting]) " to its owner's hand")),
          -- A spell returns itself from the stack.
          put Zone.Hand (between "return " (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.exactly Reference.self (ObjectRef.EachSpell Filter.IsSource))) " to its owner's hand"),
          put Zone.Hand (between "return " many " to their owners' hands"),
          put Zone.Hand (between "return " many " to their owner's hand"),
          put Zone.Hand (between "return " (Reference.every "each " Oracle.Filter.Singular) " to its owner's hand"),
          put Zone.Hand (between "return " (Reference.inSlot (Reference.targetCard PlayerRelation.Opponent Oracle.Filter.Singular)) " to their hand"),
          put Zone.Hand (between "return " pair " from your graveyard to your hand"),
          to Zone.Hand (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "return " buried " from your graveyard to your hand"),
          -- CR 712.11a.
          Reference.forgetting $
            Grammar.embed
              (\(r, riders) -> case moving Zone.Battlefield (Just Zone.Graveyard) LibraryPlacement.defaultValue r of Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = riders}; e -> e)
              (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m, MoveToZone.riders m); _ -> Nothing)
              (Grammar.both (between "return " buried " from your graveyard to the battlefield") (Grammar.admitting (const EntryRiders.transformed) (Return.riding False Oracle.Filter.Singular))),
          -- "Choose target artifact card in your graveyard. ... Return the chosen card".
          Scope.rarely (put Zone.Battlefield (between "return " (Reference.forgetting (Reference.inSlot (Reference.pronoun "the chosen card"))) " to the battlefield")),
          at LibraryPosition.Top (between "put " one " on top of its owner's library"),
          at LibraryPosition.Bottom (between "put " one " on the bottom of its owner's library"),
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
      returned number g = Grammar.both (Grammar.before "return " (Grammar.after g " to the battlefield")) (Return.riding False number)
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
      Grammar.embed Effect.Untap (\e -> case e of Effect.Untap r -> Just r; _ -> Nothing) (Grammar.before "untap " (Grammar.choice [Reference.objects, chosenPermanents])),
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

-- | "Up to two lands", which a player picks as this happens (CR 608.2d).
chosenPermanents :: Grammar ObjectRef.ObjectRef
chosenPermanents =
  let make (n, f) =
        ObjectRef.ChosenPermanents
          ChosenPermanents.MkChosenPermanents
            { ChosenPermanents.filter = f,
              ChosenPermanents.chooser = Reference.you,
              ChosenPermanents.count = HowMany.UpTo (Just (Quantity.Literal n)),
              ChosenPermanents.total = Nothing,
              ChosenPermanents.zone = Zone.Battlefield,
              ChosenPermanents.ownZones = Set.empty,
              ChosenPermanents.selection = CardSelection.ByChoice,
              ChosenPermanents.differentIn = Set.empty
            }
      match r = case r of
        ObjectRef.ChosenPermanents c | HowMany.UpTo (Just (Quantity.Literal n)) <- ChosenPermanents.count c -> Just (n, ChosenPermanents.filter c)
        _ -> Nothing
   in Grammar.embed make match (Grammar.both (Grammar.before "up to " (Grammar.after Number.several " ")) (Noun.workedOut (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))))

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

-- | "Distribute three +1/+1 counters among one, two, or three target creatures"
-- (CR 601.2d).
distributed :: Grammar Effect
distributed =
  let tally = Grammar.before "distribute " (Grammar.after Syntax.Cost.tallied " among ")
      placing kind slot = putting (PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = Quantity.Share slot, PutCountersPart.ref = ObjectRef.InSlot slot} :| [])
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens tally,
          Grammar.parse = \s t -> do
            ((total, kind), after, rest) <- Grammar.parse tally s t
            fmap (\(slot, final, end) -> (placing kind slot, final, end)) (Grammar.parse (Reference.targetDivided total) after rest),
          -- The total is on the slot.
          Grammar.render = \s e -> case e of
            Effect.PutCounters p
              | ObjectRef.InSlot slot <- PutCounters.ref p,
                e == placing (PutCounters.kind p) slot -> do
                  total <- foldMap (foldMap pure . TargetSlot.divided) (Map.lookup slot (Scope.slots s))
                  (t1, s1) <- Grammar.render tally s (total, PutCounters.kind p)
                  (t2, s2) <- Grammar.render (Reference.targetDivided total) s1 slot
                  pure (t1 <> t2, s2)
            _ -> []
        }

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
  let spell = Reference.inSlot (Grammar.choice [Reference.targetSpell, Reference.source, Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it"), Reference.thatSpell])
      -- "If that spell is countered this way, exile it instead of putting it into
      -- its owner's graveyard" (CR 701.6a).
      going = Grammar.choice [Grammar.exactly "" Nothing, Grammar.exactly ". if that spell is countered this way, exile it instead of putting it into its owner's graveyard" (Just CounterDestination.MkCounterDestination {CounterDestination.zone = Zone.Exile, CounterDestination.position = CounteredEnd.defaultValue, CounterDestination.only = Nothing, CounterDestination.slot = Nothing})]
   in Grammar.embed
        (\(r, to) -> Effect.Counter Counter.MkCounter {Counter.ref = r, Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = to})
        (\e -> case e of Effect.Counter c -> Just (Counter.ref c, Counter.instead c); _ -> Nothing)
        (Grammar.before "counter " (Grammar.both spell going))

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

-- | "~ assigns no combat damage this turn" (CR 510.1a).
harmless :: Grammar Effect
harmless =
  let make slot = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.AssignCombatDamage CombatDamageAmount.NoCombatDamage, ModifyTarget.ref = ObjectRef.InSlot slot, ModifyTarget.each = Nothing}
      match e = case e of
        Effect.ModifyTarget m | ObjectRef.InSlot slot <- ModifyTarget.ref m -> Just slot
        _ -> Nothing
   in Grammar.embed make match (Grammar.after (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that]) " assigns no combat damage this turn")

-- | "~ can attack this turn as though it didn't have defender" (CR 702.3b).
undefending :: Grammar Effect
undefending = undefended (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular]) " can attack this turn as though it didn't have defender"

-- | That whoever the words before name can attack so, in the words given.
undefended :: Grammar SlotName.SlotName -> String -> Grammar Effect
undefended who literal =
  let of_ slot = if slot == Target.selfSlot then Filter.IsSource else Filter.IsBound slot
      make slot = Effect.WaiveRule WaiveRule.MkWaiveRule {WaiveRule.duration = Duration.UntilEndOfTurn, WaiveRule.affected = of_ slot, WaiveRule.waives = RuleWaiver.Defender, WaiveRule.while = Nothing}
      match e = case e of
        Effect.WaiveRule w -> case WaiveRule.affected w of
          Filter.IsSource -> Just Target.selfSlot
          Filter.IsBound slot -> Just slot
          _ -> Nothing
        _ -> Nothing
   in Grammar.embed make match (Grammar.after who literal)

-- | "You may cast a spell with mana value 3 or less from your hand without paying
-- its mana cost" (CR 608.2g).
castFree :: Grammar Effect
castFree =
  let make (f, whence) = Effect.OfferCast (offerOf whence (free f))
      match e = case e of
        Effect.OfferCast o -> fmap ((,) (Maybe.fromMaybe (Filter.And []) (CastOffer.restriction (OfferCast.offer o)))) (OfferCast.ref o)
        _ -> Nothing
      hand = ObjectRef.EachCardInHiddenZone EachCardInHiddenZone.MkEachCardInHiddenZone {EachCardInHiddenZone.zone = HiddenZone.Hand, EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You), EachCardInHiddenZone.filter = Nothing}
      -- What the source's own abilities exiled (CR 607.2a).
      pile = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Nothing, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      free f = (priced True) {CastOffer.restriction = Monad.guard (f /= Filter.And []) *> Just f}
      origins = Grammar.choice [Grammar.exactly " from your hand" hand, Grammar.exactly (" from among cards exiled with " <> Reference.self) pile]
   in Grammar.embed make match (Grammar.before "you may cast " (Grammar.after (Grammar.both (Syntax.Cost.articled Noun.Spell) origins) " without paying its mana cost"))

-- | An offer to cast one of those cards as this resolves (CR 608.2g).
offerOf :: ObjectRef.ObjectRef -> CastOffer.CastOffer -> OfferCast.OfferCast
offerOf whence offer = OfferCast.MkOfferCast {OfferCast.ref = Just whence, OfferCast.outsideTheGame = False, OfferCast.caster = Reference.you, OfferCast.optionality = CastObligation.Optional, OfferCast.verb = PermissionVerb.Cast, OfferCast.offer = offer, OfferCast.repetition = CastRepetition.Once, OfferCast.copied = False, OfferCast.controlWhileResolving = False, OfferCast.slot = Nothing}

-- | Cast for its cost, or without paying its mana cost.
priced :: Bool -> CastOffer.CastOffer
priced free = CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = free, CastOffer.payingInstead = Nothing, CastOffer.payingManaValue = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing}

-- | "You may cast target instant or sorcery card from your graveyard without
-- paying its mana cost. If that spell would be put into your graveyard, exile it
-- instead" (CR 608.2g, CR 614.1a).
regranting :: Grammar [Effect]
regranting =
  let slot = SlotName.MkSlotName (Text.pack "spell")
      offer (chosen_, free) = offerOf (ObjectRef.InSlot chosen_) (priced free)
      exiled =
        Effect.Replace
          Replace.MkReplace
            { Replace.duration = Duration.Indefinite,
              Replace.uses = Uses.Unlimited,
              Replace.origin = ReplacementOrigin.Other,
              Replace.condition = Nothing,
              Replace.effect =
                ReplacementEffect.ZoneChangeR
                  ZoneChangeR.MkZoneChangeR
                    { ZoneChangeR.matching = ZoneChangePattern.MkZoneChangePattern {ZoneChangePattern.whenDestination = Just Zone.Graveyard, ZoneChangePattern.whoseObject = ControllerRelation.Related PlayerRelation.AnyPlayer, ZoneChangePattern.whatObject = Filter.IsBound slot, ZoneChangePattern.whenDiscarded = Nothing, ZoneChangePattern.causedBy = Nothing, ZoneChangePattern.duringResolution = False},
                      ZoneChangeR.destination = Zone.Exile,
                      ZoneChangeR.revealing = False,
                      ZoneChangeR.shuffling = False,
                      ZoneChangeR.position = LibraryPosition.defaultValue,
                      ZoneChangeR.optional = False,
                      ZoneChangeR.counters = Nothing,
                      ZoneChangeR.riders = Seq.empty
                    }
            }
      make (o, away) = if away then [Effect.OfferCast (offer o) {OfferCast.slot = Just slot}, exiled] else [Effect.OfferCast (offer o)]
      match es = case es of
        Effect.OfferCast o : rest | Just (ObjectRef.InSlot chosen_) <- OfferCast.ref o -> Just ((chosen_, CastOffer.withoutPayingManaCost (OfferCast.offer o)), not (Foldable.null rest))
        _ -> Nothing
      card = Grammar.choice (fmap (\relation -> Reference.targetCard relation Oracle.Filter.Singular) [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer])
      cost = Grammar.choice [Grammar.exactly " without paying its mana cost" True, Grammar.exactly "" False]
      instead = Grammar.choice (fmap (\whose -> Grammar.exactly (". If that spell would be put into " <> whose <> " graveyard, exile it instead") True) ["your", "a", "their"] <> [Grammar.exactly "" False])
   in Reference.forgetting (Grammar.embed make match (Grammar.before "you may cast " (Grammar.both (Grammar.both card cost) instead)))

-- | "You may cast spells this turn as though they had flash" (CR 611.2a).
allowed :: Grammar [Effect]
allowed =
  let make e = Effect.AffectPlayers AffectPlayers.MkAffectPlayers {AffectPlayers.duration = Duration.UntilEndOfTurn, AffectPlayers.players = AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.You), AffectPlayers.effect = e}
      match e = case e of
        Effect.AffectPlayers a -> Just (AffectPlayers.effect a)
        _ -> Nothing
   in Grammar.embed (fmap make) (traverse match) Casting.allowed

-- | How long the first of the pieces instructions are said in may be: "add
-- {G}{G}" is never two, which would double the wordings with each mana.
cuts :: [Effect] -> [Int]
cuts es =
  let symbol e = case e of
        Effect.AddMana a | ManaProduction.OfType _ <- ManaAddition.production a -> Just (ManaAddition.restriction a, ManaAddition.count a)
        _ -> Nothing
      joined a b = Maybe.isJust (symbol a) && symbol a == symbol b
   in Grammar.between (\a b -> separable a b && not (joined a b)) es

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
          Grammar.exactly "forage" Effect.Forage,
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
      -- "Gets +1/+1 for each creature you control", which the words put after a
      -- duration following it.
      increased = Grammar.partial multiplied divided (Grammar.both resizing each)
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
            grown = opened gets (Grammar.choice [resizing, increased])
            keywords = opened gains (Static.granted quotation)
         in Grammar.choice
              [ -- What one thing alone is for each of, the words put last.
                Grammar.only (opened gets (Grammar.choice [resized, Scope.rarely increased])),
                -- "Gains trample and gets +2/+2".
                Grammar.partial (\(ks, p) -> Just (ks <> [p])) (\as -> case List.unsnoc as of Just (ks@(_ : _), p) -> Just (ks, p); _ -> Nothing) (Grammar.both keywords (Grammar.before " and" grown)),
                Grammar.embed (uncurry (:)) List.uncons (Grammar.both grown (Grammar.before " and" keywords)),
                keywords,
                Grammar.only (Grammar.before " " (Static.sturdy (if mood == Had then Oracle.Filter.Plural else number)))
              ]
      said number = Grammar.embed make match (Grammar.both (Reference.subject number) (verbs number))
      -- "Target Elf creature gets +2/+2 and has trample for as long as ~ remains
      -- tapped", which no other duration words so.
      having number =
        let (gets, has) = case number of
              Oracle.Filter.Singular -> (" gets ", "has ")
              Oracle.Filter.Plural -> (" get ", "have ")
            keywords = Grammar.before has (Static.granted quotation)
            worded = Grammar.choice [Grammar.before " " keywords, Grammar.embed (uncurry (:)) List.uncons (Grammar.both (Grammar.before gets resizing) (Grammar.before " and " keywords))]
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
      -- By an amount said at the sentence's end, the duration being said first or
      -- last. Other changes are written with it last alone, for the wordings of
      -- several together would be too many.
      computed e = case fmap snd (modified e) of
        Just (Modification.ModifyPowerToughness c) -> case ModifyPowerToughness.power c of
          Quantity.Literal _ -> False
          _ -> True
        _ -> False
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

-- | A change to what objects are, until end of turn or for good: "~ becomes a
-- 3/3 Elemental creature until end of turn. It's still a land.", "target creature
-- loses all abilities and becomes a blue Frog with base power and toughness
-- 1/1", "target creature becomes the color of your choice" (CR 611.2, CR 613.1).
altered :: Mood -> Grammar [Effect]
altered mood =
  let quality q = Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = q, ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = QualityChooser.Player Reference.you, ChooseQuality.among = Nothing}
      modify duration r m = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = duration, ModifyTarget.modification = m, ModifyTarget.ref = r, ModifyTarget.each = Nothing}
      make ((duration, (r, ss)), final) = do
        (q, ms) <- Becoming.taken ss
        Monad.guard (Foldable.any Becoming.isMaking ms && (duration /= Duration.Indefinite || lasting r ms))
        kept <- maybe (Just ms) (const (Becoming.retained ms)) final
        let (bound, whom) = case r of
              ObjectRef.EachMatching f | Becoming.disturbed f kept -> ([binding r], ObjectRef.InSlot boundSlot)
              _ -> ([], r)
            -- A choice is made when the change that reads it is reached (CR 608.2c).
            (before, after) = List.break Becoming.reads_ kept
        Just (bound <> fmap (modify duration whom) before <> foldMap (pure . quality) q <> fmap (modify duration whom) after)
      -- "Enchanted creature loses all abilities" is a static ability, and "target
      -- creature loses all abilities" an instruction.
      lasting r ms =
        Foldable.any (\m -> case m of Modification.CardType {} -> True; Modification.CreatureSubtype {} -> True; Modification.LandSubtype {} -> True; Modification.Subtype {} -> True; Modification.Colors {} -> True; Modification.ChosenColor _ -> True; Modification.ChosenSubtype {} -> True; _ -> False) ms || case r of
          ObjectRef.InSlot slot -> slot /= Target.selfSlot
          _ -> False
      matches es_ = do
        let (group, es) = case es_ of
              Effect.BindObjects b : rest -> (Just (BindObjects.objects b), rest)
              _ -> (Nothing, es_)
        (q, changes) <- case List.partition (\e -> case e of Effect.ChooseQuality _ -> True; _ -> False) es of
          ([], _) -> [(Nothing, es)]
          ([Effect.ChooseQuality c], rest) -> [(Just (ChooseQuality.quality c), rest)]
          _ -> []
        (ref, duration, ms) <- foldMap pure (changedAlike changes)
        let r = Maybe.fromMaybe ref group
        Monad.guard (Foldable.any Becoming.isMaking ms && Foldable.all Becoming.isSayable ms)
        let said final ms' = ((duration, (r, Becoming.steps q ms')), final)
        -- "In addition to its other types" is said sooner than "it's still a land".
        said Nothing ms : (flip (said . Just . Becoming.Still) <$> Becoming.unretained ms <*> Becoming.stillTypes ms)
      resized = Grammar.embed Becoming.Change (\s -> case s of Becoming.Change m -> Just m; _ -> Nothing) resizing
      several_ :: Grammar [Modification.Modification Ability] -> Grammar [Becoming.Step]
      several_ = Grammar.partial (Just . fmap Becoming.Change) (Monad.mfilter (not . Foldable.null) . traverse (\s -> case s of Becoming.Change m -> Just m; _ -> Nothing))
      verb number =
        let plural = mood == Had || number == Oracle.Filter.Plural
            says one many = if plural then many else one
         in Grammar.choice
              [ Grammar.before (says "becomes " "become ") (Grammar.choice [several_ (Becoming.described quotation Count.amount number), several_ (Grammar.only (Becoming.coloring number)), Becoming.electing number]),
                Grammar.before (says "has " "have ") (several_ (Grammar.only (Becoming.based Count.amount))),
                Grammar.before (says "loses " "lose ") (several_ Becoming.losing),
                Grammar.before (says "gets " "get ") (Grammar.only resized),
                Grammar.before (says "gains " "gain ") (Grammar.choice [Becoming.shielding, several_ (Grammar.exactly "all creature types" [Modification.AddEverySubtype SubtypeFamily.CreatureType]), several_ (Static.granted quotation)])
              ]
      -- Only a spell's colors are changed as it is one.
      spelt = Reference.inSlot (Grammar.choice [Reference.targetSpell, Reference.targetSpellOrPermanent])
      verbs = Becoming.joined between . verb
      between a b = case (a, b) of
        (Becoming.Change x, Becoming.Change y) -> Becoming.separate x y
        (Becoming.Choose _, _) -> False
        _ -> True
      forGood = Grammar.exactly "" Duration.Indefinite
      -- "All creatures become black and all lands become Swamps until end of turn"
      -- says how long of both.
      ending g = g {Grammar.parse = \s t -> Monad.mfilter (\(_, _, rest) -> not (Foldable.any (\w -> Text.isPrefixOf (Text.pack w) rest) [" and ", ", and "])) (Grammar.parse g s t)}
      timed :: Oracle.Filter.Number -> Grammar (Duration.Duration, (ObjectRef.ObjectRef, [Becoming.Step]))
      timed number =
        let told = Grammar.both (Grammar.after (Grammar.choice (Reference.subject number : (Monad.guard (number == Oracle.Filter.Singular) *> [spelt]))) " ")
            -- "Has base power and toughness 4/4 until end of turn and gains trample
            -- until end of turn".
            severally = Grammar.whereSaid [" until end of turn and "] (Scope.rarely (Grammar.both (Grammar.exactly "" Duration.UntilEndOfTurn) (Grammar.admitting (const ((> 1) . Foldable.length . snd)) (told (Grammar.chunked (Grammar.word " and ") (Grammar.after (verbs number) " until end of turn"))))))
         in Grammar.choice
              ( [Grammar.partial (\(x, d) -> Just (d, x)) (\(d, x) -> Just (x, d)) (Grammar.both (told (verbs number)) (Grammar.choice [Time.trailing, ending forGood])), severally]
                  <> (Monad.guard (mood == Stated) *> [Grammar.both Time.leading (ending (told (verbs number)))])
              )
      whole = Grammar.choice (fmap (\number -> Grammar.both (timed number) (Becoming.stillAfter number)) [Oracle.Filter.Singular, Oracle.Filter.Plural])
      -- "They" after a group asked once are those it was.
      naming es s = case es of
        Effect.BindObjects _ : _ -> boundTogether s
        _ -> s
   in Reference.noting
        naming
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens whole,
            -- One of these is in all such words, and to look is cheaper than to read.
            Grammar.parse = Grammar.parse (Grammar.whereSaid ["become", " base ", "lose", "protection from the color of your choice", "all creature types"] (Grammar.partial make (const Nothing) whole)),
            Grammar.render = \s es -> take 24 $ do
              said@(_, final) <- filter ((== Just es) . make) (matches es)
              (t, after) <- Grammar.render whole s said
              -- What X is ends its own sentence, after which 'retaining' says this.
              Monad.guard (Maybe.isNothing final || Scope.defined after == Scope.defined s)
              pure (t, after)
          }

-- | Whether two instructions in a row may be written apart. What an object is made
-- in one breath is not, which would be to word it in every way there is.
separable :: Effect -> Effect -> Bool
separable a b =
  let making e = case e of
        Effect.ModifyTarget m -> Becoming.isMaking (ModifyTarget.modification m)
        _ -> False
   in case (a, b) of
        (Effect.ChooseQuality _, Effect.ModifyTarget _) -> False
        (Effect.BindObjects _, _) -> False
        _ -> not (Maybe.isJust (changedAlike [a, b]) && (making a || making b))

-- | What some changes to the same objects for as long change, how long, and how.
changedAlike :: [Effect] -> Maybe (ObjectRef.ObjectRef, Duration.Duration, [Modification.Modification Ability])
changedAlike es = do
  ts <- traverse (\e -> case e of Effect.ModifyTarget m -> Just m; _ -> Nothing) es
  t <- Maybe.listToMaybe ts
  Monad.guard (Foldable.all (\x -> ModifyTarget.ref x == ModifyTarget.ref t && ModifyTarget.duration x == ModifyTarget.duration t) ts)
  Just (ModifyTarget.ref t, ModifyTarget.duration t, fmap ModifyTarget.modification ts)

-- | "~ becomes an X/X Elemental creature, where X is ... . It's still a land.":
-- the last sentence is of the first, whatever that ends with (CR 205.1b).
retaining :: Grammar [Effect] -> Grammar [Effect]
retaining g =
  let again es ms = fmap (\(e, m) -> case e of Effect.ModifyTarget x -> Effect.ModifyTarget x {ModifyTarget.modification = m}; _ -> e) (zip es ms)
      whole = Grammar.choice (fmap (Grammar.both g . Becoming.stillAfter) [Oracle.Filter.Singular, Oracle.Filter.Plural])
      make (es, final) = do
        _ <- final
        (_, _, ms) <- changedAlike es
        fmap (again es) (Becoming.retained ms)
      read_ = Grammar.partial make (const Nothing) whole
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = Grammar.parse (Grammar.whereSaid [", where x is "] (Grammar.whereSaid [". it's still ", ". they're still "] read_)),
          Grammar.render = \s es -> do
            (_, _, ms) <- foldMap pure (changedAlike es)
            before <- Becoming.unretained ms
            (t, after) <- Grammar.render g s (again es before)
            let number = if Text.isInfixOf (Text.pack " becomes ") t then Oracle.Filter.Singular else Oracle.Filter.Plural
            still <- Becoming.stillTypes ms
            (final, end) <- Grammar.render (Becoming.stillAfter number) after (Just (Becoming.Still still))
            pure (t <> final, end)
        }

-- | "~ loses this ability and becomes an Aura enchantment with enchant creature.
-- Attach it to target creature. You may pay {W} to end this effect" (CR 116.2c),
-- the ability losing itself by the name 'Quotation.activated' gives it.
licid :: Grammar [Effect]
licid =
  let becoming = [Modification.LoseNamedAbility Quotation.losingItself, Modification.CardType ChangeMode.Replace CardType.Enchantment, Modification.Subtype ChangeMode.Replace Subtype.Aura, Modification.GainEnchant (TargetSlot.required Pool.Creatures Nothing)]
      make (slot, price) = fmap (\m -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilPaid (UntilPaid.MkUntilPaid Reference.you price), ModifyTarget.modification = m, ModifyTarget.ref = ObjectRef.InSlot Target.selfSlot, ModifyTarget.each = Nothing}) becoming <> [Effect.Attach slot]
      match es = case es of
        Effect.ModifyTarget m : rest
          | Duration.UntilPaid (UntilPaid.MkUntilPaid _ price) <- ModifyTarget.duration m,
            Just (_, Effect.Attach slot) <- List.unsnoc rest ->
              Just (slot, price)
        _ -> Nothing
   in Grammar.embed make match $
        Grammar.both
          (Grammar.before (Reference.self <> " loses this ability and becomes an Aura enchantment with enchant creature. Attach it to ") (Reference.targetPermanent Oracle.Filter.Singular))
          (Grammar.before ". You may pay " (Grammar.after Syntax.Cost.cost " to end this effect"))

-- | "An opponent gains control of ~", one you choose (CR 608.2d).
surrendered :: Grammar [Effect]
surrendered =
  let slot = SlotName.MkSlotName (Text.pack "opponent")
      chosenBy = Effect.ChoosePlayer ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Nothing, ChoosePlayer.slot = slot, ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = Reference.you, ChoosePlayer.perspective = Reference.you}
   in Grammar.embed (\e -> [chosenBy, e]) (\es -> case es of [_, e] -> Just e; _ -> Nothing) (Grammar.before "an opponent gains control of " (controlled (PlayerRef.InSlot slot)))

-- | "+2/+2", as an instruction gives it.
resizing :: Grammar (Modification.Modification Ability)
resizing =
  Grammar.embed
    (\(p, t) -> Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Count.floored p) (Count.floored t)))
    (\m -> case m of Modification.ModifyPowerToughness c -> Just (Count.unfloored (ModifyPowerToughness.power c), Count.unfloored (ModifyPowerToughness.toughness c)); _ -> Nothing)
    Number.change

-- | "Switch target creature's power and toughness until end of turn" (CR
-- 613.4d).
switched :: Grammar Effect
switched =
  Grammar.embed
    (\slot -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.UntilEndOfTurn, ModifyTarget.modification = Modification.SwitchPowerToughness, ModifyTarget.ref = ObjectRef.InSlot slot, ModifyTarget.each = Nothing})
    (\e -> case e of Effect.ModifyTarget m | ObjectRef.InSlot slot <- ModifyTarget.ref m -> Just slot; _ -> Nothing)
    (Grammar.before "switch " (Grammar.after (Grammar.choice [Reference.pronoun "its", Grammar.after (Grammar.choice [Reference.source, Reference.that, Reference.targetPermanent Oracle.Filter.Singular]) "'s"]) " power and toughness until end of turn"))

-- | "Exchange control of target creature you control and target creature an
-- opponent controls" (CR 701.12b).
exchanged :: Grammar Effect
exchanged =
  let one = Reference.targetPermanent Oracle.Filter.Singular
   in Grammar.embed Effect.ExchangeControl (\e -> case e of Effect.ExchangeControl sides -> Just sides; _ -> Nothing) . Reference.forgetting . Grammar.before "exchange control of " $
        Grammar.choice
          [ Grammar.embed (ControlSides.BetweenSlots . uncurry ControlSlots.MkControlSlots) (\sides -> case sides of ControlSides.BetweenSlots (ControlSlots.MkControlSlots a b) -> Just (a, b); _ -> Nothing) (Grammar.both (Grammar.after one " and ") one),
            Grammar.embed ControlSides.WithSource (\sides -> case sides of ControlSides.WithSource slot -> Just slot; _ -> Nothing) (Grammar.before (Reference.self <> " and ") one),
            Grammar.embed ControlSides.WithinSlot (\sides -> case sides of ControlSides.WithinSlot slot -> Just slot; _ -> Nothing) (Reference.targetPermanent Oracle.Filter.Plural)
          ]

-- | What a player gains control of, and until when: "target creature until end
-- of turn" (CR 613.1b).
controlled :: PlayerRef.PlayerRef -> Grammar Effect
controlled who =
  let objects = Grammar.choice [Reference.objects, Reference.inSlot Reference.targetSpell]
      -- A group is read as 'seized' reads it.
      single = objects {Grammar.parse = Grammar.parse (Grammar.admitting (const (not . isGroup)) objects)}
   in Grammar.embed
        (\(r, duration) -> gaining who duration r)
        (\e -> case e of Effect.GainControl g -> Just (GainControl.ref g, GainControl.duration g); _ -> Nothing)
        (Grammar.both single gainingFor)

gaining :: PlayerRef.PlayerRef -> Duration.Duration -> ObjectRef.ObjectRef -> Effect
gaining who duration r = Effect.GainControl GainControl.MkGainControl {GainControl.duration = duration, GainControl.ref = r, GainControl.slot = Nothing, GainControl.to = who}

gainingFor :: Grammar Duration.Duration
gainingFor = Grammar.choice [Time.trailing, Grammar.exactly "" Duration.Indefinite]

-- | Whether objects are those of a description, which another instruction may
-- stop being so.
isGroup :: ObjectRef.ObjectRef -> Bool
isGroup r = case r of
  ObjectRef.EachMatching f -> f /= Filter.IsSource && f /= Filter.IsHostOfSource
  _ -> False

-- | The slot of a group named once, for the instructions about it.
boundSlot :: SlotName.SlotName
boundSlot = SlotName.MkSlotName (Text.pack "those")

binding :: ObjectRef.ObjectRef -> Effect
binding r = Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = r, BindObjects.slot = boundSlot, BindObjects.act = Nothing}

-- | The scope in which "them" is what 'binding' bound.
boundTogether :: Scope.Scope -> Scope.Scope
boundTogether s = s {Scope.antecedent = [boundSlot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = True}

-- | "All creatures until end of turn", which "them" after it means whoever came to
-- control them
-- (docs/decisions/whether-them-includes-a-permanent-whose-control-could-not-be-gained.md).
seized :: PlayerRef.PlayerRef -> Grammar [Effect]
seized who =
  let make (r, duration) = [binding r, gaining who duration (ObjectRef.InSlot boundSlot)]
      match es = case es of
        [Effect.BindObjects o, Effect.GainControl g] -> Just (BindObjects.objects o, GainControl.duration g)
        _ -> Nothing
   in Reference.noting (const boundTogether) (Grammar.embed make match (Grammar.both (Grammar.admitting (const isGroup) Reference.objects) gainingFor))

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
      investigates, manifests, discovers, incubates, amasses, extra, buries, shuffles, wins :: Grammar Effect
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
      keyworded = [investigates, manifests, discovers, incubates, amasses, extra, buries, shuffles]
      crowned, leading :: [Grammar Effect]
      -- Only one player can be the monarch (CR 726.3) or have the initiative (CR
      -- 727.3).
      crowned = fmap (Grammar.exactly (verb "become" "becomes" <> "the monarch") . Effect.BecomeMonarch . Crowned.MkCrowned Crown.Monarch) $ case who of
        PlayerRef.InSlot slot -> [MonarchTarget.InSlot slot]
        _ -> Monad.guard (who == Reference.you) *> [MonarchTarget.TheController]
      leading = Monad.guard (who == Reference.you) *> [Grammar.exactly "take the initiative" (Effect.TakeTheInitiative InitiativeTarget.TheController)]
      -- CR 701.24a.
      buries = Grammar.before (verb "shuffle" "shuffles") (Return.shuffles (person == Third) who)
      gets = Grammar.before (verb "get" "gets") (Grammar.choice (fmap (tokened who) [minBound .. maxBound]))
      spoken = [gains, loses, draws, discards, mills, scries, surveils, forfeits, wins, randomly, searches, gets, takes] <> Hand.actions verb who <> keyworded <> crowned <> leading
      takes = Grammar.before (verb "gain" "gains" <> "control of ") (controlled who)
      sacrifices, takes :: Grammar Effect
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
        Imperative -> [sacrifices, draws, discards, mills, scries, surveils, randomly, searches, takes] <> keyworded <> Hand.actions verb who
        Third -> Return.returns who : sacrifices : Pile.turns who : spoken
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
      about = informed (\s -> Grammar.depending (Grammar.after Reference.player " ") (whoever s) (performed person))
      aboutThem = informed (\s -> Grammar.depending Reference.severally (whoever s) (performed Bare))
      -- An effect on a card that names nobody is by whose hand it is in.
      whoever s es = case take 1 (foldMap actor es) of
        [] -> foldMap (pure . snd) (Scope.exposed s)
        whom -> whom
      informed g = Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (g s) s t, Grammar.render = \s es -> Grammar.render (g s) s es}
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
          Grammar.before (if person == Third then "gains control of " else "gain control of ") (seized who),
          Grammar.choice (Monad.guard (person == Third || person == Imperative) *> [Hand.wheels who]),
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
  Effect.ShuffleIntoLibrary x -> foldMap pure (ShuffleIntoLibrary.library x)
  Effect.MoveToZone m -> Return.putting (MoveToZone.ref m)
  Effect.WinGame p -> [p]
  Effect.GainControl g -> [GainControl.to g]
  Effect.Reveal r | who@(_ : _) <- atop (Reveal.ref r) -> who
  Effect.MoveToZone m | who@(_ : _) <- atop (MoveToZone.ref m) -> who
  Effect.ShuffleIntoLibrary x -> Foldable.toList (ShuffleIntoLibrary.library x)
  Effect.Cloak x -> [Cloak.player x]
  _ -> Hand.actor e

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
    -- | Whether it is a line of a table of results, which all to the end or the
    -- next line is part of (CR 706.3a).
    lined :: Bool,
    grammar :: Grammar [Clause.Clause Card.Card Ability]
  }

units :: Natural.Natural -> [Unit]
units place =
  let may = Optionality.Optional Reference.you MayPass.AllSeatsFirst
      effects = Foldable.toList . Clause.effects
      defining :: Grammar [Effect] -> Grammar [Effect]
      defining = Count.defining (SharedAmount.bind SharedAmount.counted) SharedAmount.unbind
      sentence = Reference.wanting . Grammar.distinct . earmarking . Choosing.demanded $ Grammar.choice [postponing (Grammar.choice [defining together, retaining (defining together), overall together, defining (Reference.apiece (instruction Stated))]), Grammar.only (awaiting (Grammar.choice [told, optional]))]
      together =
        let chunks = Grammar.chunkedAt (reverse . cuts) (Grammar.choice [Grammar.word " and ", apart ", then ", Scope.rarely (apart ", and "), Scope.rarely (apart ", ")]) (instruction Stated)
         in chunks {Grammar.render = \s es -> Grammar.render chunks s es <> Grammar.render enumerated s es}
      -- "Each opponent loses 1 life, you gain 1 life, and you draw a card".
      enumerated = Grammar.partial (const Nothing) (\es -> Monad.guard (Foldable.length es == 3 && Foldable.and (zipWith separable es (drop 1 es))) *> Just (fmap pure es)) (Grammar.listed "and" (instruction Stated))
      sentences = Grammar.distinct $ inBreaths sentence (Grammar.chunkedAt cuts (Grammar.choice (fmap apart [". ", ". then "])) sentence)
      -- "You may" governs what is joined to it, not the next sentence.
      offered = defining . Grammar.chunkedAt (reverse . cuts) (Grammar.choice (fmap Grammar.word [" and ", ", then "]))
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
      -- "You may choose a card from it. If you do, ... If you don't, ..."
      taking = Grammar.embed (clause may Nothing) (Just . effects) (Grammar.before "you may " (Grammar.only Hand.option))
      refusing = Grammar.embed (clause Optionality.Mandatory (Just (IfTaken.NoneTaken (ClauseIndex.MkClauseIndex place :| [])))) (Just . effects) (Grammar.before ". if you don't, " sentences)
      paying branch (payer, cs) es = (clause Optionality.Mandatory Nothing es) {Clause.payGate = Just (gate payer branch cs)}
      paid c = fmap (\g -> ((PayGate.payer g, CostChoice.unwrap (PayGate.cost g)), effects c)) (Clause.payGate c)
      youSlot = PlayerRef.InSlot Target.youSlot
      yours = Grammar.partial (Just . (,) youSlot) (\(p, cs) -> Monad.guard (p == youSlot) *> Just cs)
      -- "If it's a land card, you may ...", which governs its own sentence alone.
      asking :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
      asking = governed (Grammar.before "if " (Grammar.after (naming (Grammar.choice [Pile.condition, Hand.condition, Chance.outcome, prevailing, harmed, general])) ", "))
      governed :: Grammar Condition.Type.Condition -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
      governed what g = Grammar.partial (\(c, x) -> Monad.guard (Maybe.isNothing (Clause.condition x)) *> Just x {Clause.condition = Just c}) (\x -> fmap (\c -> (c, x {Clause.condition = Nothing})) (Clause.condition x)) (Grammar.both what g)
      -- Of a triggered ability's first words it would be its own (CR 603.4), but
      -- not after "choose target creature".
      general = Grammar.admitting (\s _ -> place > 0 || not (Scope.permanent s) || not (Foldable.null (Scope.targeted s))) (Grammar.choice [Condition.ofNamed, Reference.sourceAlone Condition.resolving])
      lining = governed Chance.row
      -- What a line says in two clauses, each asked for the same results.
      liningBoth g = Grammar.partial (\(c, cs) -> Just (fmap (\x -> x {Clause.condition = Just c}) cs)) (\cs -> case cs of x : rest | Just c <- Clause.condition x, Foldable.all ((== Just c) . Clause.condition) rest -> Just (c, fmap (\y -> y {Clause.condition = Nothing}) cs); _ -> Nothing) (Grammar.both Chance.row g)
      -- What is chosen on a condition is chosen for the sentence after it.
      told = Grammar.choice [Grammar.admitting (const (not . chosenAlone . effects)) (continued sentence (Grammar.embed (clause Optionality.Mandatory Nothing) (Just . effects) sentence)), chosenFor]
      chosenAlone es = Foldable.all (Maybe.isJust . Choosing.chosen) (es :: [Effect])
      chosenFor =
        Grammar.embed
          (\(e, es) -> clause Optionality.Mandatory Nothing (e : es))
          (\c -> case effects c of e : es@(_ : _) | chosenAlone [e] -> Just (e, es); _ -> Nothing)
          (Grammar.both (Grammar.after Choosing.choose ". ") sentence)
      -- What an "if" may ask.
      asked = naming (Grammar.choice [Pile.condition, prevailing, Condition.ofNamed, Reference.sourceAlone Condition.resolving])
      naming = Reference.noting (\c s -> s {Scope.spoken = Scope.spoken s || not (Scope.permanent s) && Condition.ofSpell c})
      -- "Draw a card if you control an artifact", asked as this resolves.
      trailing :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
      trailing g = Grammar.partial (\(x, c) -> Monad.guard (Maybe.isNothing (Clause.condition x)) *> Just x {Clause.condition = Just c}) (\x -> fmap ((,) x {Clause.condition = Nothing}) (Clause.condition x)) (Grammar.both (Grammar.unbroken g) (Grammar.choice [Grammar.before " if " asked, Grammar.before " unless " (Grammar.partial Condition.opposite Condition.opposite asked)]))
      -- "A. If c, B instead": what is done where the condition fails, the
      -- condition, and what is done where it holds. Targets of its own the second
      -- has only where the condition is known as they are chosen (CR 601.2c). What
      -- the first would make neither the condition nor the second speaks of.
      replaced :: Grammar ([Effect], (Condition.Type.Condition, [Effect]))
      replaced =
        let -- Announcing no target.
            targetless g = g {Grammar.parse = \s t -> Attempt.among (filter (\(_, after, _) -> Map.size (Scope.slots after) == Map.size (Scope.slots s))) (Grammar.parse g s t)}
            other a = Grammar.unbroken (Grammar.choice [sentence, revised a])
         in Grammar.choice
              [ against (sealing sentence) (\a -> Grammar.before ". if " (against (Grammar.after asked ", ") (\c -> (if Condition.declared c then id else targetless) (Grammar.choice [Grammar.after (other a) " instead", Grammar.before "instead " (other a)])))),
                against (sealing sentence) (\a -> Grammar.before ". " (Grammar.partial (\(b, c) -> Just (c, b)) (\(c, b) -> Just (b, c)) (Grammar.both (targetless (Grammar.after (other a) " instead if ")) asked)))
              ]
      -- "If c, B. Otherwise, A", whose second part knows nothing of the first
      -- having been done. A card put one way or the other is 'parting'.
      otherwise_ :: Grammar ([Effect], (Condition.Type.Condition, [Effect]))
      otherwise_ =
        let ask = naming (Grammar.choice [Pile.condition, prevailing, general])
            first = Grammar.choice [against (Grammar.before "if " (Grammar.after ask ", ")) (const sentence), Grammar.partial (\(b, c) -> Just (c, b)) (\(c, b) -> Just (b, c)) (Grammar.both sentence (Grammar.before " if " asked))]
         in Grammar.admitting (const (\(a, (c, _)) -> not (moving_ a && Maybe.isJust (Pile.opposite c)))) $ Grammar.partial (\((c, b), a) -> Just (a, (c, b))) (\(a, (c, b)) -> Just ((c, b), a)) (undone first (Grammar.before ". otherwise, " sentence))
      -- The two parts as clauses, the condition worked out ahead of both where the
      -- first to be done could change it (CR 608.2c).
      twice :: Bool -> (([Effect], (Condition.Type.Condition, [Effect])) -> [(Condition.Type.Condition, [Effect])]) -> ([(Condition.Type.Condition, [Effect])] -> Maybe ([Effect], (Condition.Type.Condition, [Effect]))) -> Grammar ([Effect], (Condition.Type.Condition, [Effect])) -> Grammar [Clause.Clause Card.Card Ability]
      twice binding arrange unarrange g =
        let under (c, es) = (clause Optionality.Mandatory Nothing es) {Clause.condition = Just c}
            over x = Monad.mfilter ((== x) . under) (fmap (\c -> (c, effects x)) (Clause.condition x))
            known = Grammar.partial (Just . fmap under . arrange) (traverse over Monad.>=> unarrange) g
            askedSlot = SlotName.MkSlotName (Text.pack "asked")
            bind (a, (c, b)) = case c of
              Condition.Type.Compares (Compares.MkCompares q comparison k) -> Just (clause Optionality.Mandatory Nothing [Effect.BindAmount (BindAmount.MkBindAmount q askedSlot)] : fmap under (arrange (a, (Condition.Type.Compares (Compares.MkCompares (Quantity.InSlot askedSlot) comparison k), b))))
              _ -> Nothing
            unbind cs = case cs of
              x : rest | [Effect.BindAmount (BindAmount.MkBindAmount q slot)] <- effects x -> do
                (a, (c, b)) <- traverse over rest >>= unarrange
                case c of
                  Condition.Type.Compares (Compares.MkCompares (Quantity.InSlot s) comparison k) | s == slot, slot == askedSlot -> Just (a, (Condition.Type.Compares (Compares.MkCompares q comparison k), b))
                  _ -> Nothing
              _ -> Nothing
         in if binding
              then Grammar.partial bind unbind (Grammar.admitting (const (not . Condition.settled . fst . snd)) g)
              else known {Grammar.parse = Grammar.parse (Grammar.partial (Just . fmap under . arrange) (const Nothing) (Grammar.admitting (\scope (_, (c, _)) -> Scope.lax scope || Condition.settled c) (Grammar.admitting (const (Maybe.isJust . Condition.opposite . fst . snd)) g)))}
      -- The failing part first, as "instead" has them, or last, as "otherwise".
      contrary c = case Condition.opposite c of
        -- As card data has it, of what is never below zero.
        Just (Condition.Type.Compares (Compares.MkCompares q Comparison.AtMost (Quantity.Literal 0))) | Condition.neverNegative q -> Condition.compares q Comparison.Exactly 0
        d -> Maybe.fromMaybe c d
      insteadParts (a, (c, b)) = [(contrary c, a), (c, b)]
      insteadOf xs = case xs of
        [(d, a), (c, b)] | Condition.opposes c d -> Just (a, (c, b))
        _ -> Nothing
      otherwiseParts (a, (c, b)) = [(c, b), (contrary c, a)]
      otherwiseOf xs = case xs of
        [(c, b), (d, a)] | Condition.opposes c d -> Just (a, (c, b))
        _ -> Nothing
      -- "Discard a card. If you do, draw a card" (CR 118.12).
      done = (two (Grammar.admitting (const (not . Foldable.any (\e -> later e || enters e) . effects)) told) following) {Grammar.render = \s cs -> Monad.guard (Foldable.any (Maybe.isJust . Clause.ifTaken) (drop 1 cs)) *> Grammar.render (two told following) s cs}
      -- What is only to be done later has not been done.
      later e = case e of
        Effect.ArmDelayedTrigger _ -> True
        _ -> False
      -- What a permanent does with itself first, as a cost it must pay.
      compelled = Reference.laxly (Grammar.partial (\c -> Just c {Clause.payGate = fmap (\p -> p {PayGate.obligation = PayObligation.Mandatory}) (Clause.payGate c)}) (const Nothing) (Grammar.embed (uncurry (paying (PayBranch.IfPaid Nothing))) paid (Grammar.both (yours (Syntax.Cost.options Syntax.Cost.Base)) (Grammar.before ". if you do, " sentences))))
      -- "You may pay {2}. If you don't, sacrifice ~".
      spurned = announcing (Grammar.embed (uncurry (paying PayBranch.IfNotPaid)) paid (Grammar.both payable (Grammar.before ". if you don't, " sentences)))
      -- Both branches of one payment, which is offered once.
      either_ =
        let make (payment, (es, others)) = [paying (PayBranch.IfPaid Nothing) payment es, again (paying PayBranch.IfNotPaid payment others)]
            again c = c {Clause.payGate = fmap (\p -> p {PayGate.offeredAt = Just (ClauseIndex.MkClauseIndex place)}) (Clause.payGate c)}
            match cs = case cs of
              [a, b] -> do
                (payment, es) <- paid a
                Just (payment, (es, effects b))
              _ -> Nothing
         in Grammar.embed make match (Grammar.both payable (undone (Grammar.before ". if you do, " sentence) (Grammar.choice [Grammar.before ". if you don't, " sentence, Grammar.before ". otherwise, " sentence])))
      -- What puts the card asked of somewhere else. Another instruction is one for
      -- a library with no card in it too
      -- (docs/decisions/whether-enduring-renewal-draws-when-it-reveals-nothing.md).
      moving_ :: [Effect] -> Bool
      moving_ = Foldable.all (\e -> case e of Effect.MoveToZone m | ObjectRef.InSlot slot <- MoveToZone.ref m -> Foldable.elem slot [Pile.lookedSlot, Pile.shownSlot, Pile.exiledSlot]; _ -> False)
      -- "If it's a land card, put it onto the battlefield. Otherwise, put it into
      -- your hand", which is asked of the card where it was.
      parting =
        let way = Grammar.choice [told, optional]
            under c x = x {Clause.condition = c}
            -- One you may decline is otherwise done too (Fecund Greenshell's
            -- ruling), which no opposite of the condition says.
            told_ x = Clause.optionality x == Optionality.Mandatory
            free x = Maybe.isNothing (Clause.condition x)
            -- Nothing after says "it" of a card that went one way or the other.
            alone slot x = case effects x of
              [e] -> x {Clause.effects = Seq.singleton (Pile.becoming slot e)}
              _ -> x
         in Grammar.partial
              (\(c, (x, y)) -> Monad.guard (free x && told_ x && free y && moving_ (effects y)) *> fmap (\d -> [under (Just c) (alone Nothing x), under (Just d) (alone Nothing y)]) (Pile.opposite c))
              (\cs -> case cs of [x, y] | Just c <- Clause.condition x, Just d <- Clause.condition y, Pile.opposite c == Just d, moving_ (effects y), told_ x -> Just (c, (under Nothing (alone (Just Pile.putSlot) x), under Nothing (alone (Just Pile.putSlot) y))); _ -> Nothing)
              (Grammar.both (Grammar.before "if " (Grammar.after Pile.condition ", ")) (Pile.either_ way ". otherwise, " way))
      -- "You may cast that card without paying its mana cost. If you don't, ..."
      freely = Grammar.embed (clause Optionality.Mandatory Nothing . pure) (\c -> case effects c of [e] -> Just e; _ -> Nothing) (Grammar.before "you may " Pile.casting)
      -- "You may play the exiled card without paying its mana cost if ..."
      provided = Grammar.partial (\(c, x) -> Just c {Clause.condition = Just x}) (\c -> fmap ((,) c {Clause.condition = Nothing}) (Clause.condition c)) (Grammar.both freely (Grammar.before " if " (Reference.sourceAlone Condition.resolving)))
      declined =
        Grammar.embed (clause Optionality.Mandatory (Just (IfTaken.NoneTaken (ClauseIndex.MkClauseIndex place :| [])))) (Just . effects) $
          Grammar.before ". if you don't" (Grammar.choice [Grammar.before ", " sentences, Scope.rarely (Grammar.before " cast it, " sentences), Scope.rarely (Grammar.before " cast that card, " sentences), Scope.rarely (Grammar.before " cast that card this way, " sentences)])
      -- What revealing the card is followed by, since nothing stops a reveal.
      revealed = Reference.laxly (Grammar.partial (\(a, b) -> Just a {Clause.effects = Clause.effects a <> Clause.effects b}) (const Nothing) (Grammar.both (Grammar.choice [asking optional, optional]) following))
      -- Nor does anything stop the choice of a quality.
      settledOn = Reference.laxly (Grammar.partial (\(a, b) -> Monad.guard (Foldable.all (Maybe.isJust . Choosing.chosen) (Clause.effects a)) *> Just a {Clause.effects = Clause.effects a <> Clause.effects b}) (const Nothing) (Grammar.both optional following))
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
            (Grammar.both (Grammar.both (Grammar.after Reference.player " may ") (Syntax.Cost.options Syntax.Cost.Base)) (Grammar.choice [Grammar.before ". if that player doesn't, " sentences, Grammar.before ". if they don't, " sentences]))
      anyone = PlayerRef.Relative PlayerRelation.AnyPlayer
      -- "Unless any player pays {2}": while none has.
      unpaid =
        announcing $
          Grammar.embed
            (\(es, cs) -> paying PayBranch.IfNonePaid (anyone, cs) es)
            (fmap (\((_, cs), es) -> (es, cs)) . paid)
            (Grammar.both sentence (Grammar.before " unless any player " (Syntax.Cost.options Syntax.Cost.Third)))
      -- "Any player may sacrifice a creature. If a player does, counter ~."
      invited =
        announcing $
          Grammar.embed
            (\(cs, es) -> paying (PayBranch.IfPaid Nothing) (anyone, cs) es)
            (paid Monad.>=> \((payer, cs), es) -> Monad.guard (payer == anyone) *> Just (cs, es))
            (Grammar.both (Grammar.before "any player may " (Syntax.Cost.options Syntax.Cost.Plural)) (Grammar.before ". if a player does, " sentences))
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
      -- What must be done rather than may, which the ability asks of itself
      -- whether it was (CR 603.12). Tokens created instead of others would each be
      -- one it was done for.
      prompted =
        Grammar.partial
          (\(es, a) -> Monad.guard (not (Foldable.any (\e -> creates e || later e || enters e) es)) *> Just (clause Optionality.Mandatory Nothing (es <> [a])))
          ( \c -> do
              Monad.guard (c == clause Optionality.Mandatory Nothing (effects c))
              (es, a) <- List.unsnoc (effects c)
              Monad.guard (not (Foldable.null es) && not (Foldable.any creates es)) *> Just (es, a)
          )
          (Grammar.both sentence (Grammar.embed Reflexive.arm Reflexive.payload (Grammar.before ". when you do, " (separately modal))))
      -- Exiled instead, a card was not returned (CR 614.6), which the ability
      -- cannot tell: "cr-603-12-back-for-more-s-creature-exiled-instead-fights-nothing".
      enters e = case e of
        Effect.MoveToZone m -> MoveToZone.zone m == Zone.Battlefield
        _ -> False
      creates e = case e of
        Effect.Create _ -> True
        Effect.CreateCopy _ -> True
        _ -> False
      -- "You may exile ~. When you do, ...", asked of whether it was exiled.
      vanished =
        let exiledSlot = SlotName.MkSlotName (Text.pack "exiled")
            gone r = case moving Zone.Exile Nothing LibraryPlacement.defaultValue r of
              Effect.MoveToZone m -> [Effect.MoveToZone m {MoveToZone.slot = Just exiledSlot}]
              e -> [e]
            -- The card the source became, which its name is once it has left.
            became = Grammar.admitting (\st _ -> Scope.departed st == Just Target.selfSlot) (Grammar.exactly Reference.self Target.becameSlot)
            did = Condition.least 1 (Quantity.Count (Count.Type.MkCount (Scope.Type.OverBound BoundReading.AsBound exiledSlot) (Filter.And []) Aggregation.Members))
         in Grammar.embed
              (\(r, a) -> [clause may Nothing (gone r), (clause Optionality.Mandatory Nothing [a]) {Clause.condition = Just did}])
              (\cs -> case fmap effects cs of [[Effect.MoveToZone m], [a]] -> Just (MoveToZone.ref m, a); _ -> Nothing)
              (Grammar.both (Grammar.before "you may exile " (Reference.inSlot (Grammar.choice [became, Reference.pronoun "it", Grammar.admitting (\st _ -> Maybe.isNothing (Scope.departed st)) Reference.source]))) (Grammar.embed Reflexive.arm Reflexive.payload (Grammar.before ". when you do, " (separately modal))))
      -- "Exile target card from a graveyard. If it was a creature card, ...", asked
      -- of the card in exile, which is a new object (CR 400.7).
      exhumed =
        let exiledSlot = SlotName.MkSlotName (Text.pack "exiled")
            from relation = Reference.inSlot (Reference.targetCard relation Oracle.Filter.Singular)
            gone r = case moving Zone.Exile Nothing LibraryPlacement.defaultValue r of
              Effect.MoveToZone m -> [Effect.MoveToZone m {MoveToZone.slot = Just exiledSlot}]
              e -> [e]
            was f = Condition.least 1 (Quantity.Count (Count.Type.MkCount (Scope.Type.OverBound BoundReading.AsBound exiledSlot) f Aggregation.Members))
         in Grammar.embed
              (\((r, f), es) -> [clause Optionality.Mandatory Nothing (gone r), (clause Optionality.Mandatory Nothing es) {Clause.condition = Just (was f)}])
              ( \cs -> case cs of
                  [a, b] | [Effect.MoveToZone m] <- effects a, Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _)) <- Clause.condition b -> Just ((MoveToZone.ref m, Count.Type.filter n), effects b)
                  _ -> Nothing
              )
              (Grammar.both (Grammar.both (Grammar.before "exile " (Grammar.choice (fmap from [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer]))) (Grammar.before ". if it was " (Grammar.after (Syntax.Cost.single Noun.Card) ", "))) sentence)
      two g h = Grammar.partial (\(a, b) -> Just [a, b]) (\cs -> case cs of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both g h)
   in [ MkUnit {size = 1, bare = True, closing = False, lined = False, grammar = Grammar.admitting (\s _ -> not (Scope.lent s)) (Grammar.only plain)},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = settled (Grammar.only optional)},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = settled (Grammar.only permitted)},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = Grammar.only (Grammar.embed (clause (Optionality.Optional (PlayerRef.Relative PlayerRelation.AnyPlayer) MayPass.AllSeatsFirst) Nothing) (Just . effects) Hand.together)},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = Grammar.MkGrammar {Grammar.opens = Grammar.opens (two optional following), Grammar.parse = \s t -> Monad.guard (Scope.lax s || Foldable.null (Attempt.readings (Grammar.parse gated s t))) *> Grammar.parse (two optional following) s t, Grammar.render = Grammar.render (two optional following)}},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = settled (Grammar.choice [Grammar.mentioning "instead" (twice False insteadParts insteadOf replaced), Grammar.mentioning ". otherwise, " (twice False otherwiseParts otherwiseOf otherwise_)])},
        MkUnit {size = 3, bare = False, closing = False, lined = False, grammar = settled (Grammar.choice [Grammar.mentioning "instead" (twice True insteadParts insteadOf replaced), Grammar.mentioning ". otherwise, " (twice True otherwiseParts otherwiseOf otherwise_)])},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = settled (Grammar.only (Grammar.choice [asking told, asking optional, revealed, settledOn, conditioned, provided]))},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = settled (Grammar.only (Grammar.choice [Grammar.mentioning " if " (Grammar.choice [trailing told, trailing optional]), Grammar.mentioning " unless " (trailing told)]))},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = settled (Grammar.mentioning ". if you do, " done)},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = settled (Grammar.only (Grammar.choice [Grammar.mentioning ". if you do, " compelled, Grammar.mentioning ". if you don't, " spurned]))},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = settled (Grammar.mentioning ". if you do, " either_)},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = settled (two (asking optional) following)},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = settled parting},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = settled (two freely declined)},
        MkUnit {size = 1, bare = False, closing = False, lined = True, grammar = settled (Grammar.only (lining (Grammar.choice [plain, optional])))},
        MkUnit {size = 2, bare = False, closing = False, lined = True, grammar = settled (liningBoth (two optional (Grammar.choice [following, Grammar.before ". " plain])))},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = two taking following},
        MkUnit {size = 3, bare = False, closing = False, lined = False, grammar = Grammar.embed (uncurry (:)) List.uncons (Grammar.both taking (two following refusing))},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = Grammar.only gated},
        MkUnit {size = 1, bare = False, closing = True, lined = False, grammar = Grammar.only (Grammar.choice [reflexive, Grammar.mentioning ". when you do, " prompted])},
        MkUnit {size = 2, bare = False, closing = True, lined = False, grammar = Grammar.mentioning ". when you do, " vanished},
        MkUnit {size = 2, bare = False, closing = False, lined = False, grammar = Grammar.mentioning ". if it was " exhumed},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = Grammar.only unless},
        MkUnit {size = 2, bare = False, closing = False, grammar = Grammar.mentioning " unless " . priceLast $ two first (Grammar.before ", then " unless)},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = Grammar.only refused},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = Grammar.only invited},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = Grammar.only unpaid},
        MkUnit {size = 1, bare = False, closing = False, lined = False, grammar = Grammar.only monstrosity}
      ]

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
  let before_ s after = after {Scope.pile = Scope.pile s, Scope.antecedent = if Foldable.null (Scope.antecedent s) then Scope.antecedent after else Scope.antecedent s, Scope.called = if Foldable.null (Scope.antecedent s) then Scope.called after else Scope.called s, Scope.plural = if Foldable.null (Scope.antecedent s) then Scope.plural after else Scope.plural s}
   in Grammar.MkGrammar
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
-- "create five of those tokens".
revised :: [Effect] -> Grammar [Effect]
revised es =
  let amounted n = traverse (SharedAmount.amounts (const (Just (Quantity.Literal n)))) es
      stated e = case e of
        Effect.DealDamage d | [p] <- Foldable.toList (DealDamage.parts d) -> Just (DamagePart.quantity p)
        Effect.Create c | Foldable.null (Create.also c) -> Just (Create.quantity c)
        Effect.CreateCopy c -> Just (CreateCopy.quantity c)
        _ -> Nothing
      copies n = case es of
        [Effect.CreateCopy c] -> Just [Effect.CreateCopy c {CreateCopy.quantity = Quantity.Literal n}]
        _ -> amounted n
      said = Grammar.partial copies (\others -> case others of [e] | Just (Quantity.Literal n) <- stated e, copies n == Just others -> Just n; _ -> Nothing)
   in case es of
        [Effect.DealDamage d] | Foldable.length (DealDamage.parts d) == 1 -> said (Grammar.choice (fmap (\who -> Grammar.before (who <> " deals ") (Grammar.after Grammar.digits " damage")) ["it", Reference.self]))
        [Effect.Create c] | Foldable.null (Create.also c) -> said (Grammar.before "create " (Grammar.after Number.several " of those tokens"))
        [Effect.CreateCopy _] -> said (Grammar.before "create " (Grammar.after Number.several " of those tokens"))
        _ -> Grammar.choice []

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
              -- What chance decides then is asked of then, by sentences this would
              -- leave behind.
              Monad.guard (Foldable.length es == 1 && Scope.slots after == Scope.slots s && Scope.filled after == Scope.filled s && Scope.chance after == Scope.chance s)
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

-- | Whether a cost has an X.
varying :: Cost.Type.Cost Keyword.Keyword -> Bool
varying c = Foldable.elem ManaSymbol.Variable (foldMap ManaCost.unwrap (Cost.Type.mana c)) || Syntax.Cost.announcing (Cost.Type.components c)

-- | What a cost paid as an ability resolves has named after it: the one creature
-- sacrificed is "that creature", and nothing else is.
spending :: NonEmpty (Cost.Type.Cost Keyword.Keyword) -> Scope.Scope -> Scope.Scope
spending costs before =
  let s = if Foldable.any varying costs then before {Scope.known = max Scope.Paid (Scope.known before)} else before
   in case costs of
        cost :| []
          | nouns@(_ : _) <- Syntax.Cost.victims (Cost.Type.components cost) ->
              let sacrificed = s {Scope.victim = nouns}
               in if Foldable.elem (Text.pack "creature") nouns
                    then sacrificed {Scope.antecedent = filter (== Target.selfSlot) (Scope.antecedent s), Scope.befallen = [Target.sacrificedSlot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False, Scope.joint = []}
                    else sacrificed
        _ -> s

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

-- | A mode's clauses and the period closing them (CR 608.2c).
clauses :: Grammar [Clause.Clause Card.Card Ability]
clauses =
  let from place after line = Grammar.choice (fmap (unit place) (filter (\u -> not (maybe False bare after && bare u) && lined u == line && (line || not (maybe False lined after))) (units place)))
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
                (Grammar.both (sealed u) (more (place + Int.toNaturalSaturating (size u)) u))
      more place u =
        Grammar.choice
          [ Grammar.exactly "." [],
            next (Grammar.choice (fmap apart [". ", ". then "])) (from place (Just u) False),
            -- A line of a table is printed as one.
            next (Grammar.choice [apart ".\n", Scope.rarely (apart ". ")]) (from place (Just u) True),
            -- "Scry 3, then you may reveal the top card of your library".
            Scope.rarely (next (apart ", then ") (Grammar.ahead "you may " (from place (Just u) False))),
            -- "Mill three cards, then you may return ..."
            Grammar.partial (Just . snd) (\cs -> Monad.guard (afterBare && not (Foldable.null cs)) *> Just ((), cs)) (Grammar.both (apart ", then ") (Grammar.admitting (const (Foldable.any voluntary . take 1)) (from place True)))
          ]
      next joint rest = Grammar.partial (Just . snd) (\cs -> Monad.guard (not (Foldable.null cs)) *> Just ((), cs)) (Grammar.both joint rest)
   in harming (from 0 Nothing False)

-- | Whether a clause is a player's to take or leave, or to pay for.
voluntary :: Clause.Clause Card.Card Ability -> Bool
voluntary c = Clause.optionality c /= Optionality.Mandatory || Maybe.isJust (Clause.payGate c)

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
mode =
  let -- "The exiled card" of 'Pile.casting' is what another ability exiled (CR
      -- 607.2a), so not where this one exiles something.
      linked e = case e of
        Effect.OfferCast o | Just (ObjectRef.EachCardInExiledPile _) <- OfferCast.ref o -> True
        _ -> False
      exiles e = case e of
        Effect.MoveToZone m -> MoveToZone.zone m == Zone.Exile
        _ -> False
      sound m = not (Foldable.any linked (Mode.allEffects m) && Foldable.any exiles (Mode.allEffects m))
      either_ = Grammar.choice [clauses, choosing clauses]
      -- What a line of a table is done to is best chosen before the roll.
      worded = either_ {Grammar.render = \s cs -> Grammar.render (if rolling cs then Grammar.choice [choosing clauses, clauses] else either_) s cs}
   in Grammar.admitting (const sound) (moded worded)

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
choosing g =
  let chosenBefore joints = Grammar.before "choose " (Grammar.choice (fmap (Grammar.after (Grammar.choice [Reference.targetPermanent Oracle.Filter.Singular, Reference.targetPermanent Oracle.Filter.Plural, Reference.targetCardFrom PlayerRelation.You Nothing " in your graveyard" Oracle.Filter.Singular])) joints))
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
            -- A number worked out may be said apart from what is done with them.
            Monad.guard (Foldable.any (worked . TargetSlot.count) (Scope.slots s) || Maybe.isJust (Scope.wanted s) || rolling a || not (Foldable.any (Map.null . Scope.slots . snd) (Grammar.render g s a)))
            slot <- Map.keys (Scope.slots s)
            (t1, s1) <- Grammar.render (chosenBefore [if rolling a then ", then " else ". "]) s slot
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
        Monad.guard (Scope.modes s && Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) ["} or {", "}, or {", "} or x {", "} or one mana of the chosen color"])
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
      -- "Choose one. If ~ was kicked, choose both instead." (CR 700.2), which
      -- number is asked as the spell is cast.
      changing :: Grammar ModeSelection.ModeSelection
      changing =
        let commanding = Grammar.exactly ("you control a commander as you cast " <> Reference.self) (Condition.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Filter.And [Filter.IsCommander, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))))
            others =
              Grammar.spelled
                [ (Text.pack "you may choose both", ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 2)),
                  (Text.pack "choose both", ModeSelection.ChooseExactly 2)
                ]
         in Grammar.embed
              (\(c, more) -> ModeSelection.ChooseInstead ChooseInstead.MkChooseInstead {ChooseInstead.condition = c, ChooseInstead.ordinary = ModeSelection.ChooseExactly 1, ChooseInstead.instead = more})
              (\m -> case m of ModeSelection.ChooseInstead x -> Just (ChooseInstead.condition x, ChooseInstead.instead x); _ -> Nothing)
              (Grammar.before "choose one. if " (Grammar.both (Grammar.after (Grammar.choice [commanding, Condition.resolving]) ", ") (Grammar.after others " instead. ")))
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
            (memory, select, rest) <-
              ( do
                  (header, memory, select) <- Attempt.each headers
                  rest <- Attempt.strip header t
                  pure (memory, select, rest)
              )
                <> fmap (\(selection, _, rest) -> (ModeMemory.NoMemory, \n -> Monad.guard (n == 2) *> Just selection, rest)) (Grammar.parse changing s t)
            (modes, after, end) <- among s rest
            selection <- foldMap pure (select (List.genericLength modes))
            pure (payload selection memory modes, after, end),
          Grammar.render = \s m -> do
            let modes = Foldable.toList (Modal.modes m)
            (header, memory, select) <- headers <> fmap (\(header, _) -> (header, ModeMemory.NoMemory, \n -> Monad.guard (n == (2 :: Natural.Natural)) *> Just (Modal.selection m))) (Grammar.render changing s (Modal.selection m))
            selection <- foldMap pure (select (List.genericLength modes))
            Monad.guard (Foldable.length modes > 1 && m == payload selection memory modes)
            -- Some wordings of each, the shortest, fewer the more modes there are
            -- to combine.
            let few :: Int
                few = case Foldable.length modes of
                  2 -> 24
                  3 -> 8
                  4 -> 6
                  _ -> 1
            ts <- traverse (take few . List.sortOn Text.length . ListUtils.nubOrd . take 1024 . fmap fst . Grammar.render mode s) modes
            pure (header <> Text.unwords (fmap (Text.pack "\8226 " <>) ts), s)
        }
