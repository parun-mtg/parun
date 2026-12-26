{-# LANGUAGE Safe #-}

-- Instructions (CR 608.2c) as sentences: "Destroy target creature", "you gain 3
-- life", "target creature gets +2/+2 and gains trample until end of turn".
module Parun.Oracle.Syntax.Effect where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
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
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Token as Token
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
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
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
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
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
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
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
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
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.Zone as Zone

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
  let commands = [Grammar.only (Grammar.choice [move, status, stack, special, counters, exchanged, switched, Pile.look]), mana, repeated]
      statements = [Grammar.only (damage mood), Grammar.only (acts mood), change mood, altered mood, players mood]
   in -- A pile's words come first below, a card in a library not being returned.
      Grammar.distinct . Reference.noting (\es s -> s {Scope.trailing = Foldable.all modifying es}) . Grammar.choice $ case mood of
        Stated -> Grammar.only (Grammar.choice [prohibited, unblockable, elided, Grammar.exactly "the Ring tempts you" Effect.TemptWithTheRing, vote, parley]) : impulse : licid : surrendered : fmap Pile.instruction [Pile.Told, Pile.Allowed] <> statements <> commands
        Offered -> Pile.instruction Pile.Offered : commands <> [performed Second Reference.you]
        Had -> statements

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
      slot = Grammar.admitting (\s _ -> Scope.trailing s && Foldable.null (Scope.gathered s)) (Reference.pronoun "")
   in Grammar.choice [unblocked slot "can't be blocked", dealing (Grammar.after slot "deals ")]

-- | "~ deals 2 damage to any target", "it deals 1 damage to each creature and
-- each player", "target creature you control deals damage equal to its power to
-- another target creature" (CR 120).
damage :: Mood -> Grammar Effect
damage mood =
  let verb = if mood == Had then " deal " else " deals "
      -- "It" stays what it was: "~ deals 2 damage to it".
      named = Grammar.exactly Reference.self Target.selfSlot
      dealers = Grammar.choice [named, Reference.granting, Reference.lastKnown (Reference.pronoun "it"), Reference.lastKnown Reference.that, Reference.targetPermanent Oracle.Filter.Singular]
   in dealing (Grammar.after dealers verb)

-- | Damage by whom the words before it name.
dealing :: Grammar SlotName.SlotName -> Grammar Effect
dealing dealers =
  let make dealer parts =
        Effect.DealDamage
          DealDamage.MkDealDamage
            { DealDamage.parts = Seq.fromList (fmap (\(n, r) -> DamagePart.MkDamagePart r n) parts),
              DealDamage.dealer = if dealer == Target.selfSlot then Nothing else Just dealer,
              DealDamage.dealers = Nothing,
              DealDamage.excess = Nothing,
              DealDamage.tally = Nothing,
              DealDamage.damaged = Nothing,
              DealDamage.excessTally = Nothing,
              DealDamage.unpreventable = False
            }
      match e = case e of
        Effect.DealDamage d -> Just (fmap (\p -> (DamagePart.quantity p, DamagePart.ref p)) (Foldable.toList (DealDamage.parts d)))
        _ -> Nothing
      told e = case e of
        Effect.DealDamage d -> [Maybe.fromMaybe Target.selfSlot (DealDamage.dealer d)]
        _ -> []
   in Grammar.depending dealers told (\dealer -> Grammar.embed (make dealer) match (dealt dealer))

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
      sacrifice :: Grammar ObjectRef.ObjectRef -> Grammar Effect
      sacrifice =
        Grammar.embed
          (\r -> Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect r Sacrificer.EffectController Nothing Nothing))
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
      named = Reference.inSlot (Grammar.choice [Reference.source, Reference.pronoun "it"])
      -- The card the source became is taken to be in your graveyard; what another
      -- creature became is in its owner's.
      buried = Grammar.admitting (\s r -> r == ObjectRef.InSlot Target.selfSlot || Foldable.elem Target.selfSlot (Scope.antecedent s)) named
      -- The card the source became as it died, which its name then means (CR
      -- 400.7).
      fallen = Grammar.admitting (\s _ -> Scope.departed s == Just Target.selfSlot) (Grammar.exactly Reference.self (ObjectRef.InSlot Target.becameSlot))
      -- "That player" after it, its owner.
      owned e s = case e of
        Effect.MoveToZone m | ObjectRef.InSlot slot <- MoveToZone.ref m -> s {Scope.whom = Just (PlayerRef.HolderOfBound Holder.Owner Hop.Itself slot)}
        _ -> s
      one = Reference.inSlot (Grammar.choice [Grammar.admitting (\s _ -> Scope.permanent s) Reference.source, Reference.pronoun "it", Reference.targetPermanent Oracle.Filter.Singular])
      many = Grammar.choice [Reference.inSlot (Reference.targetPermanent Oracle.Filter.Plural), Reference.every "all " Oracle.Filter.Plural]
   in Grammar.choice
        [ destroy Regenerability.Regenerable (Grammar.before "destroy " Reference.objects),
          destroy Regenerability.CantBeRegenerated (unregenerated Reference.object ["it", "that creature"]),
          destroy Regenerability.CantBeRegenerated (unregenerated (Grammar.choice [Reference.every "all " Oracle.Filter.Plural, Reference.every "each " Oracle.Filter.Singular]) ["they", "those creatures"]),
          Reference.preferring (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.exactly ("exile " <> Reference.self) Effect.ExileThisSpell)) (put Zone.Exile (Grammar.before "exile " (Reference.preferring fallen (Grammar.choice [Reference.objects, anyones])))),
          Reference.noting owned (put Zone.Hand (between "return " (Grammar.choice [one, Reference.hosting]) " to its owner's hand")),
          -- A spell returns itself from the stack.
          put Zone.Hand (between "return " (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.exactly Reference.self (ObjectRef.EachSpell Filter.IsSource))) " to its owner's hand"),
          put Zone.Hand (between "return " many " to their owners' hands"),
          put Zone.Hand (between "return " many " to their owner's hand"),
          put Zone.Hand (between "return " (Reference.every "each " Oracle.Filter.Singular) " to its owner's hand"),
          put Zone.Hand (between "return " (Reference.inSlot (Reference.targetCard PlayerRelation.Opponent Oracle.Filter.Singular)) " to their hand"),
          put Zone.Hand (between "return " yours " to your hand"),
          put Zone.Hand (between "return " pair " from your graveyard to your hand"),
          to Zone.Hand (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "return " buried " from your graveyard to your hand"),
          -- The card becomes a new object (CR 400.7), which "it" would then be.
          put Zone.Battlefield (between "return " (Reference.forgetting yours) " to the battlefield"),
          at LibraryPosition.Top (between "put " one " on top of its owner's library"),
          at LibraryPosition.Top (between "put " yours " on top of your library"),
          at LibraryPosition.Bottom (between "put " one " on the bottom of its owner's library"),
          at LibraryPosition.Bottom (between "put " yours " on the bottom of your library"),
          sacrifice (Grammar.before "sacrifice " named)
        ]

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
      Grammar.embed Effect.Transform (\e -> case e of Effect.Transform r -> Just r; _ -> Nothing) (Grammar.before "transform " (Reference.inSlot (Grammar.choice [Reference.source, Reference.pronoun "it"]))),
      Grammar.embed (regenerate . matching) regenerated (Grammar.before "regenerate " (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.targetPermanent Oracle.Filter.Singular])),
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
  let on =
        Grammar.partial
          (\((n, kind), r) -> Just (n, (kind, r)))
          (\(n, (kind, r)) -> Just ((n, kind), r))
          (Grammar.both (Grammar.after Syntax.Cost.tallied " on ") Reference.bearer)
   in Grammar.embed
        (\(n, (kind, r)) -> PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = Count.sourced n, PutCountersPart.ref = r})
        (\part -> Just (Count.unsourced (PutCountersPart.quantity part), (PutCountersPart.kind part, PutCountersPart.ref part)))
        (Grammar.choice [on, Count.perEach on])

-- | "Counter target spell" (CR 701.6).
stack :: Grammar Effect
stack =
  Grammar.embed
    (\r -> Effect.Counter Counter.MkCounter {Counter.ref = r, Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing})
    (\e -> case e of Effect.Counter c -> Just (Counter.ref c); _ -> Nothing)
    (Grammar.before "counter " (Reference.inSlot (Grammar.choice [Reference.targetSpell, Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it"), Reference.thatSpell])))

-- | "Target creature can't block this turn."
prohibited :: Grammar Effect
prohibited =
  Grammar.embed
    (\r -> Effect.Prohibit Prohibit.MkProhibit {Prohibit.what = Prohibition.Block, Prohibit.duration = Duration.UntilEndOfTurn, Prohibit.affected = RestrictedCreatures.Named r})
    (\e -> case e of Effect.Prohibit p | RestrictedCreatures.Named r <- Prohibit.affected p -> Just r; _ -> Nothing)
    ( Grammar.choice
        [ Grammar.after (Reference.inSlot (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular])) " can't block this turn",
          Grammar.after (Reference.inSlot (Reference.targetPermanent Oracle.Filter.Plural)) " can't block this turn"
        ]
    )

-- | "Target creature can't be blocked this turn except by Walls" (CR 509.1b).
unblockable :: Grammar Effect
unblockable =
  let named = [Reference.source, Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular, Reference.targetPermanent Oracle.Filter.Plural, Reference.pronouns "they"]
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
          [ Grammar.partial (\slot -> Just (slot, Hop.Itself)) (\(slot, hop) -> Monad.guard (hop == Hop.Itself) *> Just slot) (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular]),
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

-- | A change to what permanents are until end of turn (CR 611.2): power and
-- toughness first, then keywords and quoted abilities.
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
      verbs number =
        let (gets, gains) = case number of
              Oracle.Filter.Singular | mood /= Had -> ((" gets ", [" gets an additional ", " also gets "]), (" gains ", [" also gains "]))
              _ -> ((" get ", [" get an additional ", " also get "]), (" gain ", [" also gain "]))
            opened (literal, others) g = Grammar.choice (Grammar.before literal g : fmap (\other -> Grammar.heard (Grammar.before other g)) others)
            grown = opened gets resized
            keywords = opened gains (Static.granted quotation)
         in Grammar.choice
              [ Grammar.only grown,
                -- "Gains trample and gets +2/+2".
                Grammar.partial (\(ks, p) -> Just (ks <> [p])) (\as -> case List.unsnoc as of Just (ks@(_ : _), p) -> Just (ks, p); _ -> Nothing) (Grammar.both keywords (Grammar.before " and" grown)),
                Grammar.embed (uncurry (:)) uncons (Grammar.both grown (Grammar.before " and" keywords)),
                keywords
              ]
      uncons as = case as of
        a : rest -> Just (a, rest)
        [] -> Nothing
      said number = Grammar.embed make match (Grammar.both (Reference.subject number) (verbs number))
      together :: Grammar [Effect]
      -- Several subjects share one duration, or each has its own, which is how
      -- they are written.
      together = (Grammar.distinct (Grammar.chunked (Grammar.word " and ") one)) {Grammar.render = Grammar.render one}
      one :: Grammar [Effect]
      one = Grammar.choice [said Oracle.Filter.Singular, said Oracle.Filter.Plural]
      quoting e = case fmap snd (modified e) of
        Just (Modification.GainAbility _) -> True
        _ -> False
      saying wanted = Grammar.admitting (const ((== wanted) . Foldable.any quoting))
      leading = Grammar.before "until end of turn, " together
   in -- A quoted ability comes last, so the duration is said before it.
      Grammar.choice
        ( (Monad.guard (mood == Stated) *> [saying True leading])
            <> [Grammar.after together " until end of turn"]
            <> (Monad.guard (mood == Stated) *> [Grammar.heard (saying False leading)])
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
      forTheTurn = Grammar.exactly "" Duration.UntilEndOfTurn
      forGood = Grammar.exactly "" Duration.Indefinite
      -- "All creatures become black and all lands become Swamps until end of turn"
      -- says how long of both.
      ending g = g {Grammar.parse = \s t -> Monad.mfilter (\(_, _, rest) -> not (Text.isPrefixOf (Text.pack " and ") rest)) (Grammar.parse g s t)}
      -- The duration said once, or of each part.
      whole_ g = (Grammar.chunked (Grammar.word " and ") g) {Grammar.render = Grammar.render g}
      timed :: Oracle.Filter.Number -> Grammar (Duration.Duration, (ObjectRef.ObjectRef, [Becoming.Step]))
      timed number =
        let told = Grammar.both (Grammar.after (Grammar.choice (Reference.subject number : (Monad.guard (number == Oracle.Filter.Singular) *> [spelt]))) " ")
         in Grammar.choice
              ( [ -- "Has base power and toughness 4/4 until end of turn and gains
                  -- trample until end of turn".
                  Grammar.both forTheTurn (told (whole_ (Grammar.after (verbs number) " until end of turn"))),
                  Grammar.both forGood (ending (told (verbs number)))
                ]
                  <> (Monad.guard (mood == Stated) *> [Grammar.both forTheTurn (Grammar.before "until end of turn, " (ending (told (verbs number))))])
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
            Grammar.parse = Grammar.parse (Grammar.partial make (const Nothing) whole),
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
          Grammar.parse = \s t -> Monad.guard (Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) [", where x is "] && Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) [". it's still ", ". they're still "]) *> Grammar.parse read_ s t,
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
gainingFor = Grammar.choice [Grammar.exactly " until end of turn" Duration.UntilEndOfTurn, Grammar.exactly "" Duration.Indefinite]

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
   in Grammar.before
        "add "
        ( Grammar.choice
            [ Grammar.separated (Grammar.word "") typed,
              picking (Grammar.choice [Grammar.separated (Grammar.word "") (Grammar.embed ManaProduction.OfType (\p -> case p of ManaProduction.OfType t -> Just t; _ -> Nothing) symbol), Grammar.partial (Just . pure) (\ps -> case ps of [p] -> Just p; _ -> Nothing) ofChosen]) (add (Quantity.Literal 1)),
              Grammar.only (Grammar.embed (add (Quantity.Literal 1)) (\e -> case e of Effect.AddMana a -> Just (ManaAddition.production a); _ -> Nothing) ofChosen),
              Grammar.only (Noun.having (Set.member Scope.Color) (counted ManaProduction.Chosen " mana of the chosen color")),
              Grammar.only eitherKind,
              Grammar.only mixed,
              Grammar.only (Grammar.embed (uncurry add) (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a, ManaAddition.production a); _ -> Nothing) (Grammar.both (Grammar.after (Number.thatMuch "that much") " ") (Grammar.embed ManaProduction.OfType (\p -> case p of ManaProduction.OfType t -> Just t; _ -> Nothing) symbol))),
              Grammar.only (Grammar.exactly "one mana of any color" (add (Quantity.Literal 1) (ManaProduction.AnyColor ColorSpread.OneColor))),
              Grammar.only (counted (ManaProduction.AnyColor ColorSpread.OneColor) " mana of any one color"),
              Grammar.only (counted (ManaProduction.AnyColor ColorSpread.AnyCombination) " mana in any combination of colors")
            ]
        )

-- | The mana one mode adds of an "or" of several (CR 106.4): the scope says
-- which when parsing, and what the other modes add when rendering.
picking :: Grammar [ManaProduction.ManaProduction] -> (ManaProduction.ManaProduction -> Effect) -> Grammar [Effect]
picking g make =
  let options = Grammar.listed "or" g
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens options,
          Grammar.parse = \s t -> do
            (i, n) <- foldMap pure (Scope.picked s)
            (choices, after, rest) <- Grammar.parse options s t
            Monad.guard (List.genericLength choices == n)
            kind <- Attempt.each (take 1 (List.genericDrop i choices))
            pure (fmap make kind, after, rest),
          Grammar.render = \s es -> do
            Monad.guard (Foldable.elem es (fmap (fmap make) (Scope.offered s)))
            Grammar.render options s (Scope.offered s)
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
      drawn = Grammar.choice [cards, Grammar.heard (Number.counted "additional card" "additional cards")]
      life = Grammar.choice [Count.scaled (Grammar.after Number.amount " life"), Grammar.after Number.measured " life", Grammar.before "life equal to " Count.amount]
      pair = PlayerQuantity.MkPlayerQuantity who
      draws, discards, mills, scries, surveils, gains, loses, forfeits, randomly, searches, gets :: Grammar Effect
      draws = Grammar.embed (\n -> Effect.Draw Draw.MkDraw {Draw.player = who, Draw.quantity = n, Draw.slot = Nothing, Draw.drawers = Nothing, Draw.counted = Nothing, Draw.among = Nothing}) (\e -> case e of Effect.Draw d -> Just (Draw.quantity d); _ -> Nothing) (Grammar.before (verb "draw" "draws") drawn)
      discards = Grammar.embed (\n -> Effect.Discard (Discard.Counted CountedDiscard.MkCountedDiscard {CountedDiscard.player = who, CountedDiscard.quantity = n, CountedDiscard.discarded = Nothing, CountedDiscard.revealed = False})) (\e -> case e of Effect.Discard (Discard.Counted d) | not (CountedDiscard.revealed d) -> Just (CountedDiscard.quantity d); _ -> Nothing) (Grammar.before (verb "discard" "discards") cards)
      mills = Grammar.embed (\n -> Effect.Mill Mill.MkMill {Mill.player = who, Mill.quantity = n, Mill.tally = Nothing, Mill.slot = Nothing}) (\e -> case e of Effect.Mill m -> Just (Mill.quantity m); _ -> Nothing) (Grammar.before (verb "mill" "mills") cards)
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
      searches = Grammar.before (case person of Third -> "searches their library for "; _ -> "search your library for ") (searched who)
      investigates, manifests, discovers, incubates, amasses, extra, shuffles, wins :: Grammar Effect
      investigates = Grammar.exactly (unspaced "investigate" "investigates") (investigated who)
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
      shuffles = Grammar.exactly (unspaced "shuffle" "shuffles") (Effect.Shuffle who)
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
      spoken = [gains, loses, draws, discards, mills, scries, surveils, forfeits, wins, randomly, searches, gets, takes] <> keyworded <> crowned <> leading
      takes = Grammar.before (verb "gain" "gains" <> "control of ") (controlled who)
      sacrifices, takes :: Grammar Effect
      -- CR 701.21a: the player chooses, whether or not the words say so.
      sacrifices =
        Grammar.embed
          (\(n, f) -> Effect.PlayerSacrifices PlayerSacrifices.MkPlayerSacrifices {PlayerSacrifices.players = case who of PlayerRef.InSlot slot -> PlayerRef.EachInSlot slot; _ -> who, PlayerSacrifices.who = Nothing, PlayerSacrifices.filter = f, PlayerSacrifices.also = [], PlayerSacrifices.quantity = n, PlayerSacrifices.permanents = Nothing, PlayerSacrifices.buried = Nothing, PlayerSacrifices.selection = CardSelection.ByChoice})
          (\e -> case e of Effect.PlayerSacrifices c -> Just (PlayerSacrifices.quantity c, PlayerSacrifices.filter c); _ -> Nothing)
          (Grammar.admitting (const (Foldable.notElem (Filter.Not Filter.IsSource) . Noun.conjuncts . snd)) . Grammar.before "sacrifices " $ Grammar.choice [Grammar.after offerings " of their choice", Grammar.heard offerings])
      offerings :: Grammar (Quantity.Quantity, Noun.Conjunct)
      offerings =
        Grammar.choice
          [ Grammar.partial (\f -> Just (Quantity.Literal 1, f)) (\(n, f) -> Monad.guard (n == Quantity.Literal 1) *> Just f) (Syntax.Cost.articled Noun.Permanent),
            Grammar.both (Grammar.after Number.manifold " ") (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
          ]
   in Grammar.choice $ case person of
        -- "Gain 3 life" is no instruction Oracle text gives; "you gain" is.
        Imperative -> [draws, discards, mills, scries, surveils, randomly, searches, takes] <> keyworded
        Third -> sacrifices : spoken
        _ -> spoken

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

-- | What a search is for and where it is put, after which the library is
-- shuffled (CR 701.23a, CR 701.24b).
searched :: PlayerRef.PlayerRef -> Grammar Effect
searched who =
  let make (f, destination) =
        Effect.Search
          Search.MkSearch
            { Search.searcher = who,
              Search.owner = who,
              Search.zones = Set.singleton Zone.Library,
              Search.outsideTheGame = False,
              Search.quantity = Just (Quantity.Literal 1),
              Search.filter = f,
              Search.descriptions = Seq.empty,
              Search.upTo = False,
              Search.destination = destination,
              Search.counters = Map.empty,
              Search.under = Nothing,
              Search.subject = Nothing,
              Search.slot = Nothing,
              Search.handSlot = Nothing,
              Search.librarySlot = Nothing,
              Search.differentIn = Set.empty,
              Search.exactly = False,
              Search.andOr = False,
              Search.portion = Nothing,
              Search.selection = CardSelection.ByChoice,
              Search.total = Nothing,
              Search.sharing = Nothing
            }
      match e = case e of
        Effect.Search x -> Just (Search.filter x, Search.destination x)
        _ -> Nothing
      its = ["it", "that card", "the card"]
      your = case who of
        PlayerRef.Relative PlayerRelation.You -> "your"
        _ -> "their"
      said :: [(String, SearchDestination.SearchDestination)] -> [(Text.Text, SearchDestination.SearchDestination)]
      said = fmap (Bifunctor.first Text.pack)
      puts verb = Foldable.concatMap (\c -> said [(", put " <> c <> " into " <> your <> " hand, then shuffle", verb)]) its
      onto = Foldable.concatMap (\c -> said [(", put " <> c <> " onto the battlefield, then shuffle", SearchDestination.Battlefield), (", put " <> c <> " onto the battlefield, then shuffle " <> your <> " library", SearchDestination.Battlefield), (" and put " <> c <> " onto the battlefield. then shuffle", SearchDestination.Battlefield), (", put " <> c <> " onto the battlefield tapped, then shuffle", SearchDestination.BattlefieldTapped)]) its
      tops first rest = Foldable.concatMap (\c -> said [(", then shuffle and put " <> c <> " on top", first)] <> foldMap (\(place, d) -> said [(", then shuffle and put " <> c <> " " <> place <> " from the top", d)]) rest) its
      nth = Foldable.concatMap (\n -> fmap (\w -> (Text.unpack w, SearchDestination.Top (Integer.toNaturalSaturating (n - 1)))) (Prose.ordinal n)) [2 .. 10]
      revealing :: [(Text.Text, SearchDestination.SearchDestination)] -> [(Text.Text, SearchDestination.SearchDestination)]
      revealing entries = foldMap (\r -> fmap (Bifunctor.first (Text.pack r <>)) entries) [", reveal it", ", reveal that card"]
      destinations = Grammar.spelled (puts SearchDestination.Hand <> onto <> tops (SearchDestination.Top 0) nth <> revealing (puts SearchDestination.RevealThenHand <> tops SearchDestination.RevealThenTop []))
   in Grammar.embed make match (Grammar.both (Syntax.Cost.articled Noun.Card) destinations)

-- | What one player does, one thing or several.
players :: Mood -> Grammar [Effect]
players mood =
  let person = if mood == Had then Bare else Third
      -- The player is read first and says who the rest is about.
      about = Grammar.depending (Grammar.after Reference.player " ") (take 1 . foldMap actor) (performed person)
      aboutThem = Grammar.depending Reference.severally (take 1 . foldMap actor) (performed Bare)
   in Grammar.choice
        ( (if mood == Stated then [performed Imperative Reference.you, Grammar.before "you " (performed Second Reference.you)] else [])
            <> [about, aboutThem]
        )

-- | One thing a player does, or several run together: "mill two cards, draw two
-- cards, then discard two cards".
performed :: Person -> PlayerRef.PlayerRef -> Grammar [Effect]
performed person who =
  let g = action person who
      -- One "create" is one instruction, however many kinds it lists (CR 608.2f),
      -- its kinds entering alike.
      make (tapped, (n, c) :| more) = Effect.Create (creating who EntryRiders.defaultValue {EntryRiders.tapped = tapped} n c) {Create.also = fmap (uncurry CreatePart.MkCreatePart) more}
      alike ks = do
        (_, (tapped, _)) :| _ <- NonEmpty.nonEmpty ks
        Monad.guard (Foldable.all ((== tapped) . fst . snd) ks)
        fmap ((,) tapped) (NonEmpty.nonEmpty (fmap (fmap snd) ks))
      created :: Grammar Effect
      created =
        Grammar.embed
          make
          (\e -> case e of Effect.Create c -> Just (EntryRiders.tapped (Create.riders c), fmap (\part -> (CreatePart.quantity part, CreatePart.card part)) (Create.parts c)); _ -> Nothing)
          (Grammar.partial alike (\(tapped, ks) -> Just (fmap (fmap ((,) tapped)) (NonEmpty.toList ks))) (Grammar.listed "and" (Token.tokens quotation)))
      -- Card data names no player where it is you.
      whose = if who == Reference.you then PlayerRef.Relative PlayerRelation.You else who
      emblem :: Grammar Effect
      emblem = Grammar.embed (\c -> Effect.CreateEmblem CreateEmblem.MkCreateEmblem {CreateEmblem.card = c, CreateEmblem.player = whose}) (\e -> case e of Effect.CreateEmblem c -> Just (CreateEmblem.card c); _ -> Nothing) (Token.emblem quotation)
   in Grammar.choice
        [ Grammar.only g,
          Grammar.before (if person == Third then "gains control of " else "gain control of ") (seized who),
          Grammar.before (if person == Third then "gets " else "get ") (Reference.forgetting (Grammar.only emblem)),
          Grammar.before (if person == Third then "creates " else "create ") (Reference.forgetting (Grammar.only created)),
          Grammar.before (if person == Third then "creates " else "create ") (Reference.forgetting (Grammar.only (duplicate who))),
          Grammar.partial several several (Grammar.listed "and" g),
          Grammar.partial several several (Grammar.listed ", then" g),
          Grammar.partial (Monad.mfilter ((> 2) . Foldable.length) . Just) (Monad.mfilter ((> 2) . Foldable.length) . Just) (Grammar.separated (Grammar.word ", then ") g)
        ]

-- | "A token that's a copy of target artifact" (CR 707.2).
duplicate :: PlayerRef.PlayerRef -> Grammar Effect
duplicate who =
  let make (tapped, r) =
        Effect.CreateCopy
          CreateCopy.MkCreateCopy
            { CreateCopy.quantity = CreateCopy.defaultQuantity,
              CreateCopy.original = CopyOriginal.OfObject r,
              CreateCopy.riders = EntryRiders.defaultValue {EntryRiders.tapped = tapped},
              CreateCopy.slot = Nothing,
              CreateCopy.exceptions = [],
              CreateCopy.creator = who,
              CreateCopy.linked = False,
              CreateCopy.linkExiled = Nothing
            }
      match e = case e of
        Effect.CreateCopy c | CopyOriginal.OfObject r <- CreateCopy.original c -> Just (EntryRiders.tapped (CreateCopy.riders c), r)
        _ -> Nothing
      article = Grammar.choice [Grammar.exactly "a token that's a copy of " TapState.Untapped, Grammar.exactly "a tapped token that's a copy of " TapState.Tapped]
      original = Reference.inSlot (Reference.lastKnown (Grammar.choice [Reference.source, Grammar.admitting (\s slot -> Foldable.notElem slot (Scope.targeted s)) (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular]))
   in Grammar.embed make match (Grammar.both article original)

-- | "Exile the top card of your library. You may play that card this turn."
impulse :: Grammar [Effect]
impulse =
  let slot = SlotName.MkSlotName (Text.pack "exiled")
      top n = ObjectRef.TopOfLibrary TopOfLibrary.MkTopOfLibrary {TopOfLibrary.player = Reference.you, TopOfLibrary.count = n, TopOfLibrary.deck = Nothing, TopOfLibrary.end = LibraryPosition.Top}
      exiled n = Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = top n, MoveToZone.zone = Zone.Exile, MoveToZone.riders = EntryRiders.defaultValue, MoveToZone.slot = Just slot, MoveToZone.origin = Nothing, MoveToZone.placement = LibraryPlacement.defaultValue, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}
      played duration =
        Effect.GrantPlayFromExile
          GrantPlayFromExile.MkGrantPlayFromExile
            { GrantPlayFromExile.duration = duration,
              GrantPlayFromExile.player = Reference.you,
              GrantPlayFromExile.ref = ObjectRef.InSlot slot,
              GrantPlayFromExile.spending = ManaSpending.AsProduced,
              GrantPlayFromExile.alternativeCost = Nothing,
              GrantPlayFromExile.condition = Nothing,
              GrantPlayFromExile.verb = PermissionVerb.Play,
              GrantPlayFromExile.increase = 0,
              GrantPlayFromExile.increaseUnless = Nothing,
              GrantPlayFromExile.landEnters = TapState.Untapped,
              GrantPlayFromExile.spellEnters = TapState.Untapped,
              GrantPlayFromExile.upTo = Nothing,
              GrantPlayFromExile.keywords = [],
              GrantPlayFromExile.zone = GrantZone.Exile,
              GrantPlayFromExile.matching = Filter.And []
            }
      match es = case es of
        [Effect.MoveToZone m, Effect.GrantPlayFromExile g] | ObjectRef.TopOfLibrary t <- MoveToZone.ref m -> Just (TopOfLibrary.count t, GrantPlayFromExile.duration g)
        _ -> Nothing
      lasting those =
        Grammar.choice
          [ Grammar.exactly ("you may play " <> those <> " this turn") Duration.UntilEndOfTurn,
            Grammar.exactly ("until the end of your next turn, you may play " <> those) Duration.UntilEndOfYourNextTurn,
            Grammar.exactly ("until end of turn, you may play " <> those) Duration.UntilEndOfTurn,
            Grammar.exactly ("you may play " <> those <> " until the end of your next turn") Duration.UntilEndOfYourNextTurn
          ]
      phrased g those also = Grammar.both (Grammar.after g ". ") (Grammar.choice [lasting those, lasting also])
   in Reference.forgetting . Grammar.embed (\(n, duration) -> [exiled n, played duration]) match $
        Grammar.choice
          [ phrased (Grammar.exactly "exile the top card of your library" (Quantity.Literal 1)) "that card" "it",
            phrased (Grammar.before "exile the top " (Grammar.after Number.manifold " cards of your library")) "those cards" "them"
          ]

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

-- | "Each player reveals the top card of their library" (CR 701.20a).
parley :: Grammar Effect
parley =
  let top = ObjectRef.TopOfLibrary TopOfLibrary.MkTopOfLibrary {TopOfLibrary.player = PlayerRef.Relative PlayerRelation.AnyPlayer, TopOfLibrary.count = Quantity.Literal 1, TopOfLibrary.deck = Nothing, TopOfLibrary.end = LibraryPosition.Top}
   in Reference.noting (\_ s -> s {Scope.shown = Just Pile.revealedSlot}) . Reference.forgetting $
        Grammar.exactly "each player reveals the top card of their library" (Effect.Reveal Reveal.MkReveal {Reveal.ref = top, Reveal.slot = Just Pile.revealedSlot, Reveal.revealer = Nothing})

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
  Effect.GainControl g -> [GainControl.to g]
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

-- | A clause whose X, where one was announced, is not the payer's to choose.
announcing :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
announcing g =
  let settled c = c {Clause.payGate = fmap (\p -> p {PayGate.x = Nothing}) (Clause.payGate c)}
      open c = c {Clause.payGate = fmap (\p -> p {PayGate.x = PayGate.x (gate (PayGate.payer p) (PayGate.branch p) (CostChoice.unwrap (PayGate.cost p)))}) (Clause.payGate c)}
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
      sentence = Grammar.distinct $ Grammar.choice [defining together, retaining (defining together), overall together]
      together = Grammar.chunkedBetween separable (Grammar.choice [apart ", then ", Grammar.word " and ", Grammar.heard (apart ", ")]) (instruction Stated)
      sentences = Grammar.distinct $ Grammar.sentencedBetween separable (Grammar.choice (fmap apart [". ", ". then "])) sentence
      -- "You may" governs what is joined to it, not the next sentence.
      offered = defining . Grammar.chunkedBetween separable (Grammar.choice (fmap Grammar.word [" and ", ", then "]))
      plain = Grammar.embed (clause Optionality.Mandatory Nothing) (Just . effects) sentences
      optional = Grammar.embed (clause may Nothing) (Just . effects) (Grammar.choice [Grammar.before "you may " (offered (instruction Offered)), Grammar.before "you may have " (offered (instruction Had))])
      following = Grammar.embed (clause Optionality.Mandatory (Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex place :| [])))) (Just . effects) (Grammar.before ". if you do, " sentences)
      paying branch (payer, cs) es = (clause Optionality.Mandatory Nothing es) {Clause.payGate = Just (gate payer branch cs)}
      paid c = fmap (\g -> ((PayGate.payer g, CostChoice.unwrap (PayGate.cost g)), effects c)) (Clause.payGate c)
      youSlot = PlayerRef.InSlot Target.youSlot
      yours = Grammar.partial (Just . (,) youSlot) (\(p, cs) -> Monad.guard (p == youSlot) *> Just cs)
      -- "If it's a land card, you may ...", which governs its own sentence alone.
      asking :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
      asking g = Grammar.partial (\(c, x) -> Monad.guard (Maybe.isNothing (Clause.condition x)) *> Just x {Clause.condition = Just c}) (\x -> fmap (\c -> (c, x {Clause.condition = Nothing})) (Clause.condition x)) (Grammar.both (Grammar.before "if " (Grammar.after (Grammar.choice [Pile.condition, prevailing, general]) ", ")) g)
      -- Of a triggered ability's first words it would be its own (CR 603.4).
      general = Grammar.admitting (\s _ -> place > 0 || not (Scope.permanent s)) (Reference.sourceAlone Condition.resolving)
      told = Grammar.embed (clause Optionality.Mandatory Nothing) (Just . effects) sentence
      -- What revealing the card is followed by, since nothing stops a reveal.
      revealed = Reference.laxly (Grammar.partial (\(a, b) -> Just a {Clause.effects = Clause.effects a <> Clause.effects b}) (const Nothing) (Grammar.both (asking optional) following))
      -- What you may do and then act on having done is a cost (CR 118.12), which
      -- the pool writes either way, but for these.
      instructed c = case c of
        CostComponent.Forage _ -> True
        CostComponent.MoveThisFrom _ -> True
        CostComponent.ReturnPermanents _ -> True
        CostComponent.RevealCardsFromHand _ -> True
        _ -> False
      gated = whenPaid (Grammar.before ". if you do, " sentences)
      whenPaid g = announcing (Grammar.embed (uncurry (paying (PayBranch.IfPaid Nothing))) paid (Grammar.both payable g))
      payable = Reference.noting (spending . snd) . yours . Grammar.before "you may " . Grammar.admitting (const (not . Foldable.any (Foldable.any instructed . Cost.Type.components))) $ Syntax.Cost.options Syntax.Cost.Base
      -- "[Instructions] unless [a player] [pays]" (CR 118.12a).
      unless =
        announcing $
          Grammar.embed
            (\(es, costs) -> paying PayBranch.IfNotPaid costs es)
            (fmap (\(costs, es) -> (es, costs)) . paid)
            (Grammar.both sentence (Grammar.before " unless " (Grammar.choice [yours (Grammar.before "you " (Syntax.Cost.options Syntax.Cost.Base)), Grammar.both (Grammar.after Reference.player " ") (Syntax.Cost.options Syntax.Cost.Third), Grammar.both Reference.severally (Syntax.Cost.options Syntax.Cost.Plural)])))
      -- "Defending player may pay {4}. If that player doesn't, ...".
      refused =
        announcing $
          Grammar.embed
            (uncurry (paying PayBranch.IfNotPaid))
            paid
            (Grammar.both (Grammar.both (Grammar.after Reference.player " may ") (Syntax.Cost.options Syntax.Cost.Base)) (Grammar.choice [Grammar.before ". if that player doesn't, " sentences, Grammar.before ". if they don't, " sentences]))
      -- "Monstrosity N" (CR 701.37a), whose X other abilities may read (CR 701.37c).
      monstrous n =
        (clause Optionality.Mandatory Nothing [growing n Target.selfSlot, Effect.Designate Designate.MkDesignate {Designate.designation = Designation.Monstrous, Designate.slot = Target.selfSlot, Designate.value = case n of Quantity.Literal _ -> Nothing; _ -> Just n}])
          { Clause.condition = Just (Condition.compares (Quantity.HasDesignation Designation.Monstrous) Comparison.Exactly 0)
          }
      monstrosity = Grammar.embed monstrous (\c -> case effects c of Effect.PutCounters p : _ -> Just (PutCounters.quantity p); _ -> Nothing) (Grammar.before "monstrosity " Number.amount)
      -- CR 603.12: a payment creates the ability, whose words are the rest.
      reflexive = whenPaid (Grammar.only (Grammar.embed Reflexive.arm Reflexive.payload (Grammar.before ". when you do, " (separately modal))))
      two g h = Grammar.partial (\(a, b) -> Just [a, b]) (\cs -> case cs of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both g h)
   in [ MkUnit {size = 1, bare = True, closing = False, grammar = Grammar.only plain},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only optional},
        MkUnit {size = 2, bare = False, closing = False, grammar = Grammar.MkGrammar {Grammar.opens = Grammar.opens (two optional following), Grammar.parse = \s t -> Monad.guard (Scope.lax s || Foldable.null (Attempt.readings (Grammar.parse gated s t))) *> Grammar.parse (two optional following) s t, Grammar.render = Grammar.render (two optional following)}},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only (Grammar.choice [asking told, asking optional, revealed])},
        MkUnit {size = 2, bare = False, closing = False, grammar = two (asking optional) following},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only gated},
        MkUnit {size = 1, bare = False, closing = True, grammar = Grammar.only reflexive},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only unless},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only refused},
        MkUnit {size = 1, bare = False, closing = False, grammar = Grammar.only monstrosity}
      ]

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
   in Grammar.partial make (\es -> Monad.mfilter ((== Just es) . make) (match es)) (Grammar.both (Grammar.before "for each " (Grammar.after (Count.counting Oracle.Filter.Singular) ", ")) body)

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
      unit place u =
        Grammar.distinct $
          if closing u
            then grammar u
            else
              Grammar.partial
                (Just . uncurry (<>))
                (\cs -> Monad.guard (Foldable.length cs >= size u) *> Just (splitAt (size u) cs))
                (Grammar.both (grammar u) (more (place + Int.toNaturalSaturating (size u)) (bare u)))
      more place afterBare =
        Grammar.choice
          [ Grammar.exactly "." [],
            Grammar.partial (Just . snd) (\cs -> Monad.guard (not (Foldable.null cs)) *> Just ((), cs)) (Grammar.both (Grammar.choice (fmap apart [". ", ". then "])) (from place afterBare))
          ]
   in from 0 False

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
  let g = Grammar.choice [clauses, choosing clauses]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(cs, after, rest) -> (Mode.MkMode {Mode.clauses = Seq.fromList cs, Mode.targetSlots = Scope.slots after}, after, rest)) (Grammar.parse g s {Scope.slots = Map.empty} t),
          Grammar.render = \s m -> do
            (t, after) <- Grammar.render g s {Scope.slots = Mode.targetSlots m} (Foldable.toList (Mode.clauses m))
            -- A slot the words never announced would be lost.
            Monad.guard (Map.null (Scope.slots after))
            pure (t, after)
        }

-- | "Choose target creature." and what is done with it, where nothing done with
-- it says "target creature" itself.
choosing :: Grammar a -> Grammar a
choosing g =
  let target = Grammar.before "choose " (Grammar.after (Reference.targetPermanent Oracle.Filter.Singular) ". ")
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens target,
          Grammar.parse = \s t -> do
            (_, after, rest) <- Grammar.parse target s t
            Grammar.parse g after rest,
          Grammar.render = \s a -> do
            Monad.guard (not (Foldable.any (Map.null . Scope.slots . snd) (Grammar.render g s a)))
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
        Monad.guard (Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) ["} or {", "}, or {", "} or one mana of the chosen color"])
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
                  2 -> 12
                  3 -> 6
                  4 -> 6
                  _ -> 1
            ts <- traverse (take few . List.sortOn Text.length . take 64 . fmap fst . Grammar.render mode s) modes
            pure (header <> Text.unwords (fmap (Text.pack "\8226 " <>) ts), s)
        }
