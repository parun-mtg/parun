{-# LANGUAGE Safe #-}

-- Instructions of a word or two of their own (CR 701).
module Parun.Oracle.Syntax.KeywordAction where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Counters as Counters
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Minting as Minting
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Retargeting as Retargeting
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterDestination as CounterDestination
import qualified Parun.Types.CounteredEnd as CounteredEnd
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LosableDesignation as LosableDesignation
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PhaseDirection as PhaseDirection
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlaneswalkAway as PlaneswalkAway
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "Counter target spell" (CR 701.6).
stack :: Grammar Effect
stack =
  let spell = Reference.inSlot (Grammar.choice [Reference.targetSpellThat Retargeting.aims, Retargeting.targetAbility, Retargeting.targetEither Retargeting.aims, Reference.source, Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it"), Reference.thatSpell, Reference.asWorded])
      -- "Each spell you don't control" (CR 109.2b).
      everySpell = Grammar.embed ObjectRef.EachSpell (\r -> case r of ObjectRef.EachSpell f -> Just f; _ -> Nothing) (Grammar.before "each " (Noun.filtered Reference.spellHeld))
      going = Grammar.choice [Grammar.exactly "" Nothing, Grammar.partial (Just . Just) id diverted]
      -- What is exiled so, which "that card" then is.
      named = Reference.fillingSuch (Maybe.isJust . banished) "exiled" (banished Monad.>=> CounterDestination.slot) (\slot e -> case e of Effect.Counter c -> Effect.Counter c {Counter.instead = fmap (\d -> d {CounterDestination.slot = slot}) (Counter.instead c)}; _ -> e) (\slot _ s -> s {Scope.exiled = Just (slot, False)})
      banished e = case e of
        Effect.Counter c -> Monad.mfilter ((== Zone.Exile) . CounterDestination.zone) (Counter.instead c)
        _ -> Nothing
      -- "If that spell is countered this way, its controller may ...".
      heeded = Reference.foretold ["that spell is countered this way, its controller "] "countered" (\e -> case e of Effect.Counter c -> Counter.slot c; _ -> Nothing) (\slot e -> case e of Effect.Counter c -> Effect.Counter c {Counter.slot = slot}; _ -> e) noted
      noted slot e s = case e of
        Effect.Counter c | ObjectRef.InSlot target <- Counter.ref c -> s {Scope.deeds = Scope.MkDeed {Scope.participles = [Text.pack "countered"], Scope.done = slot, Scope.reading = BoundReading.AsBound, Scope.carded = False, Scope.already = [], Scope.besides = [], Scope.subject = Just target, Scope.by = Nothing, Scope.exhumed = False} : Scope.deeds s}
        _ -> s
   in heeded . named $
        Grammar.embed
          (\(r, to) -> Effect.Counter Counter.MkCounter {Counter.ref = r, Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = to})
          (\e -> case e of Effect.Counter c -> Just (Counter.ref c, Counter.instead c); _ -> Nothing)
          (Grammar.before "counter " (Grammar.both (Grammar.choice [spell, everySpell]) going))

-- | "Counter all other spells", "counter all spells your opponents control and all
-- abilities your opponents control", which may be counted after: "for each spell
-- countered this way".
swept :: Grammar Effect
swept =
  let ways =
        [ ("counter all other spells", ObjectRef.EachSpell (Filter.Not Filter.IsSource), ("spell countered", "spells countered")),
          ("counter all spells your opponents control and all abilities your opponents control", ObjectRef.EachOnStack (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)), ("spell and ability countered", "spells and abilities countered"))
        ]
      one (literal, r, noun) =
        Reference.foretold [" countered this way"] "countered" (\e -> case e of Effect.Counter c -> Counter.slot c; _ -> Nothing) (\slot e -> case e of Effect.Counter c -> Effect.Counter c {Counter.slot = slot}; _ -> e) (\slot _ -> Scope.tallying False noun (Quantity.InSlot slot)) $
          Grammar.exactly literal (Effect.Counter Counter.MkCounter {Counter.ref = r, Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing})
   in Reference.forgetting (Grammar.choice (fmap one ways))

-- | "If that spell is countered this way, exile it instead of putting it into its
-- owner's graveyard" (CR 701.6a), or "if a permanent spell is", of what is said to
-- be countered.
diverted :: Grammar CounterDestination.CounterDestination
diverted =
  let onto zone = CounterDestination.MkCounterDestination {CounterDestination.zone = zone, CounterDestination.position = CounteredEnd.defaultValue, CounterDestination.only = Nothing, CounterDestination.slot = Nothing}
      ends =
        Grammar.spelled $
          fmap
            (Bifunctor.first Text.pack)
            [ ("exile it instead of putting it into its owner's graveyard", onto Zone.Exile),
              ("put it into its owner's hand instead of into that player's graveyard", onto Zone.Hand),
              ("put it on top of its owner's library instead of into that player's graveyard", (onto Zone.Library) {CounterDestination.position = CounteredEnd.Stated LibraryPosition.Top}),
              ("put it on the bottom of its owner's library instead of into that player's graveyard", (onto Zone.Library) {CounterDestination.position = CounteredEnd.Stated LibraryPosition.Bottom}),
              -- A copy is no card (CR 707.10a).
              ("put that card on your choice of the top or bottom of its owner's library instead of into that player's graveyard", (onto Zone.Library) {CounterDestination.position = CounteredEnd.CounteringPlayerChooses, CounterDestination.only = Just Filter.IsCard}),
              ("put that card onto the battlefield under your control instead of into its owner's graveyard", (onto Zone.Battlefield) {CounterDestination.only = Just Filter.IsCard})
            ]
      -- What only such a spell is put there for.
      such =
        Grammar.partial
          (\(f, to) -> Just to {CounterDestination.only = Just (Noun.conjunction (foldMap Noun.conjuncts (CounterDestination.only to) <> Noun.conjuncts f))})
          (\to -> fmap (\f -> let (cards, rest) = List.partition (== Filter.IsCard) (Noun.conjuncts f) in (Noun.conjunction rest, to {CounterDestination.only = Monad.guard (not (Foldable.null cards)) *> Just Filter.IsCard})) (CounterDestination.only to))
          (Grammar.both (Grammar.after (Cost.articled Noun.Spell) " is countered this way, ") ends)
   in Grammar.before ". if " (Grammar.choice [Grammar.before "that spell is countered this way, " ends, Grammar.admitting (const ((/= Just Filter.IsCard) . CounterDestination.only)) such])

-- | "Counter target spell unless its controller pays {3}. If that spell is
-- countered this way, exile it instead ...", given what comes before.
diverting :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
diverting g =
  let make (c, to) = case Foldable.toList (Clause.effects c) of
        [Effect.Counter e] | Maybe.isNothing (Counter.instead e) -> Just c {Clause.effects = Seq.singleton (Effect.Counter e {Counter.instead = Just to})}
        _ -> Nothing
      match c = case Foldable.toList (Clause.effects c) of
        [Effect.Counter e] -> fmap ((,) c {Clause.effects = Seq.singleton (Effect.Counter e {Counter.instead = Nothing})}) (Counter.instead e)
        _ -> Nothing
   in Grammar.mentioning " countered this way, " (Grammar.partial make match (Grammar.both g diverted))

-- | "If a permanent's ability is countered this way, destroy that permanent", of
-- an ability just countered (CR 113.7a), given how an instruction is said, or
-- what the phrase book has of that permanent.
silencing :: Grammar [Effect] -> Grammar [Effect]
silencing g =
  let slot = SlotName.MkSlotName (Text.pack "permanent")
      -- What is exiled as it is countered, and what the book has of it.
      away = SlotName.MkSlotName (Text.pack "exiled")
      exiling = Just CounterDestination.MkCounterDestination {CounterDestination.zone = Zone.Exile, CounterDestination.position = CounteredEnd.defaultValue, CounterDestination.only = Nothing, CounterDestination.slot = Just away}
      sent to e = case e of
        Effect.Counter c -> Effect.Counter c {Counter.instead = to}
        _ -> e
      sending e = case e of
        Effect.Counter c -> Counter.instead c
        _ -> Nothing
      suspended =
        Grammar.partial
          (\((e, ()), es) -> Monad.guard (Maybe.isNothing (sending e)) *> Just (sent exiling e : es))
          (\es -> case es of e : rest | sending e == exiling -> Just ((sent Nothing e, ()), rest); _ -> Nothing)
          (Grammar.both (Grammar.both stack (Reference.noting (const (\s -> s {Scope.filled = Set.insert away (Scope.filled s), Scope.unread = Set.insert away (Scope.unread s)})) (Grammar.word ". "))) (booking away))
      sourced to e = case e of
        Effect.Counter c -> Effect.Counter c {Counter.sources = to}
        _ -> e
      sources e = case e of
        Effect.Counter c -> Counter.sources c
        _ -> Nothing
      named s = s {Scope.antecedent = [slot], Scope.befallen = [], Scope.called = [Text.pack "permanent"], Scope.gathered = Nothing, Scope.plural = False, Scope.filled = Set.insert slot (Scope.filled s), Scope.unread = Set.insert slot (Scope.unread s)}
      naming = Reference.noting (const named)
      asked = naming (Grammar.word ". if a permanent's ability is countered this way, ")
      joints = naming (Grammar.choice [Grammar.word ". ", Grammar.word " and "])
      booking which = let heard = Set.notMember which . Scope.unread in PhraseBook.instructions {Grammar.parse = \s t -> Monad.mfilter (\(_, after, _) -> heard after) (Grammar.parse PhraseBook.instructions s t), Grammar.render = \s es -> filter (heard . snd) (Grammar.render PhraseBook.instructions s es)}
      make ((e, ()), es) = Monad.guard (Maybe.isNothing (sources e)) *> Just (sourced (Just slot) e : es)
      match es = case es of
        e : rest | sources e == Just slot -> Just ((sourced Nothing e, ()), rest)
        _ -> Nothing
   in Grammar.choice
        [ Grammar.mentioning "'s ability is countered this way, " (Grammar.partial make match (Grammar.both (Grammar.both stack asked) g)),
          Grammar.partial make match (Grammar.both (Grammar.both stack joints) (booking slot)),
          Grammar.mentioning "if the spell is countered this way, " suspended
        ]

-- | "For each kind of counter on target permanent, put another counter of that
-- kind on it or remove one from it" (CR 122.1).
again :: Grammar Effect
again =
  let stepping step = Effect.Proliferate . Just . AnotherCounter.EachKind . flip SlotStep.MkSlotStep step
      -- "Choose a counter on target permanent. Put another counter of that kind
      -- on it."
      choosing step target closing =
        Grammar.embed
          (Effect.Proliferate . Just . AnotherCounter.ChosenKind . flip SlotStep.MkSlotStep step)
          (\e -> case e of Effect.Proliferate (Just (AnotherCounter.ChosenKind t)) | SlotStep.step t == step -> Just (SlotStep.slot t); _ -> Nothing)
          (Grammar.before "choose a counter on " (Grammar.after target closing))
      match step e = case e of
        Effect.Proliferate (Just (AnotherCounter.EachKind t)) | SlotStep.step t == step -> Just (SlotStep.slot t)
        _ -> Nothing
      each step target closing = Grammar.embed (stepping step) (match step) (Grammar.before "for each kind of counter on " (Grammar.after target closing))
   in Grammar.choice
        [ each KindStep.Another Reference.targetPermanentOrPlayer ", give that permanent or player another counter of that kind",
          each KindStep.AnotherOrRemoveOne (Reference.targetPermanent Oracle.Filter.Singular) ", put another counter of that kind on it or remove one from it",
          choosing KindStep.Another Reference.targetPermanentOrPlayer ". give that permanent or player another counter of that kind",
          choosing KindStep.Another (Reference.targetPermanent Oracle.Filter.Singular) ". put another counter of that kind on it",
          Scope.rarely (choosing KindStep.Another (Reference.targetPermanent Oracle.Filter.Singular) ". put an additional counter of that kind on that permanent"),
          choosing KindStep.AnotherOrRemoveOne Reference.targetPermanentOrSuspended ". remove that counter from that permanent or card or put another of those counters on it"
        ]

-- | Instructions of a word or two of their own.
special :: Grammar Effect
special =
  let replicated how = Effect.CopyStackObject CopyStackObject.MkCopyStackObject {CopyStackObject.ref = ObjectRef.EachOnStack Filter.IsSource, CopyStackObject.targets = how, CopyStackObject.quantity = Quantity.Recorded PlayerRecord.CommanderCasts Reference.you, CopyStackObject.copier = CopyStackObject.defaultCopier, CopyStackObject.exceptions = [], CopyStackObject.slot = Nothing, CopyStackObject.carrier = Nothing, CopyStackObject.chapter = Nothing}
      empower n = Effect.Amass Amass.MkAmass {Amass.player = Reference.you, Amass.quantity = n, Amass.kind = AmassKind.EmpowerJace, Amass.slot = Nothing}
      numbered name make match = Grammar.embed make match (Grammar.before (name <> " ") Number.amount)
   in Grammar.choice
        [ Grammar.exactly ("abandon " <> Reference.self) Effect.Abandon,
          -- CR 104.4c.
          Grammar.exactly "the game is a draw" Effect.DrawGame,
          Grammar.exactly "the player who wins this game also wins the match" Effect.WinnerWinsMatch,
          Grammar.exactly "proliferate" (Effect.Proliferate Nothing),
          Grammar.exactly "populate" (Effect.Populate Nothing),
          Grammar.exactly "learn" Effect.Learn,
          Grammar.exactly "forage" Effect.Forage,
          -- By the name 'Quotation.costing' gives it.
          Grammar.exactly (Reference.self <> " loses this ability") (Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.LoseNamedAbility Becoming.losingItself, ModifyTarget.ref = ObjectRef.InSlot Target.selfSlot, ModifyTarget.each = Nothing}),
          Grammar.exactly "time travel" Effect.TimeTravel,
          Grammar.exactly "recruit" Effect.Recruit,
          -- CR 701.31b, CR 311.7.
          Grammar.exactly "planeswalk" (Effect.Planeswalk Planeswalk.MkPlaneswalk {Planeswalk.to = Nothing, Planeswalk.away = PlaneswalkAway.FromEveryCard}),
          Grammar.exactly "chaos ensues" (Effect.ChaosEnsues Nothing),
          Grammar.exactly "venture into the dungeon" (Effect.Venture Nothing),
          Grammar.exactly "open an Attraction" Effect.OpenAttraction,
          Grammar.exactly "roll to visit your Attractions" Effect.RollToVisit,
          Grammar.choice (fmap stuck stickers),
          numbered "bolster" (\n -> Effect.Bolster (Bolster.MkBolster n Nothing)) (\e -> case e of Effect.Bolster (Bolster.MkBolster n Nothing) -> Just n; _ -> Nothing),
          numbered "adapt" Effect.Adapt (\e -> case e of Effect.Adapt n -> Just n; _ -> Nothing),
          -- CR 701.66a, CR 701.41a: each announces targets its words leave unsaid.
          Grammar.embed
            (\(n, slot) -> Effect.Earthbend Earthbend.MkEarthbend {Earthbend.quantity = n, Earthbend.ref = ObjectRef.InSlot slot})
            (\e -> case e of Effect.Earthbend b | ObjectRef.InSlot slot <- Earthbend.ref b -> Just (Earthbend.quantity b, slot); _ -> Nothing)
            (Grammar.choice (fmap (\w -> Grammar.before w (Grammar.both Number.amount Reference.earthbent)) ["earthbend ", "you earthbend "])),
          Grammar.embed
            (Counters.growing (Quantity.Literal 1))
            (\e -> case e of Effect.PutCounters p | ObjectRef.InSlot slot <- PutCounters.ref p -> Just slot; _ -> Nothing)
            (Grammar.before "support " Reference.supported),
          -- CR 701.65a.
          Grammar.embed Effect.Airbend (\e -> case e of Effect.Airbend r -> Just r; _ -> Nothing) (Grammar.before "airbend " (Grammar.choice [Reference.objects, Reference.inSlot Reference.targetCreatureOrSpell])),
          -- CR 701.72.
          Grammar.embed Effect.Assimilate (\e -> case e of Effect.Assimilate r -> Just r; _ -> Nothing) (Grammar.before "assimilate " assimilated),
          -- CR 903.8. A spell copies itself on the stack.
          Grammar.before "copy it for each time you've cast your commander from the command zone this game" $
            Grammar.admitting (\s _ -> Scope.antecedent s == [Target.selfSlot]) (Grammar.choice [Grammar.exactly "" (replicated CopyTargets.Copied), Grammar.exactly ". you may choose new targets for the copies" (replicated CopyTargets.ChosenByController)]),
          Grammar.embed empower (\e -> case e of Effect.Amass a -> Just (Amass.quantity a); _ -> Nothing) (Grammar.before "empower Jace " Number.amount)
        ]

-- | What a sticker of any kind, or of one, is called (CR 123.1).
stickers :: [(String, [StickerKind.StickerKind])]
stickers = [("a sticker", [minBound .. maxBound]), ("a name sticker", [StickerKind.Name]), ("an ability sticker", [StickerKind.Ability]), ("a power and toughness sticker", [StickerKind.PowerToughness]), ("an art sticker", [StickerKind.Art])]

-- | "Put a sticker on a nonland permanent you own" (CR 123.3).
stuck :: (String, [StickerKind.StickerKind]) -> Grammar Effect
stuck (literal, kinds) =
  Grammar.embed
    (\r -> Effect.PutSticker PutSticker.MkPutSticker {PutSticker.player = Reference.you, PutSticker.ref = r, PutSticker.kinds = Set.fromList kinds, PutSticker.ticketCap = Nothing, PutSticker.free = False, PutSticker.bound = Nothing, PutSticker.optional = False, PutSticker.from = Nothing})
    (\e -> case e of Effect.PutSticker p -> Just (PutSticker.ref p); _ -> Nothing)
    (Grammar.before ("put " <> literal <> " on ") (Grammar.choice [Picking.one, Reference.inSlot (Reference.pronoun "it")]))

-- | What is assimilated: "target creature card from a graveyard", "a creature
-- card exiled with ~" (CR 701.72).
assimilated :: Grammar ObjectRef.ObjectRef
assimilated =
  let picked f = ObjectRef.ChosenPermanents (Picking.pick HowMany.one f) {ChosenPermanents.zone = Zone.Exile}
   in Grammar.choice
        [ Reference.inSlot (Grammar.choice (Reference.targetPermanent Oracle.Filter.Singular : fmap (\whose -> Reference.targetCard whose Oracle.Filter.Singular) [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer])),
          Grammar.embed picked (\r -> case r of ObjectRef.ChosenPermanents c -> Just (ChosenPermanents.filter c); _ -> Nothing) (Grammar.before "a " (Exiled.described Oracle.Filter.Singular))
        ]

-- | What a permanent is said to do: "~ explores", "it connives", "it fights
-- target creature you don't control" (CR 701.44a, CR 701.50a, CR 701.14a).
acts :: Mood.Mood -> Grammar Effect
acts mood =
  let verb number base third = if mood == Mood.Had || number == Oracle.Filter.Plural then " " <> base else " " <> third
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
        [ -- CR 702.26d.
          Grammar.embed
            vanishing
            (\e -> case e of Effect.PhaseOut p -> Just (PhaseOut.ref p); _ -> Nothing)
            (phased mood),
          -- CR 701.15a.
          Grammar.embed
            (\(r, d) -> Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = d, ModifyTarget.modification = Modification.Goaded Nothing, ModifyTarget.ref = r, ModifyTarget.each = Nothing})
            (\e -> case e of Effect.ModifyTarget m -> Just (ModifyTarget.ref m, ModifyTarget.duration m); _ -> Nothing)
            (Grammar.both (doing "are goaded" "is goaded") (Grammar.choice [Grammar.exactly " for the rest of the game" Duration.Indefinite, Time.lingering])),
          -- CR 701.60a.
          Grammar.embed
            (Effect.Undesignate . Undesignate.MkUndesignate (LosableDesignation.Mark Designation.Suspected))
            (\e -> case e of Effect.Undesignate u -> Just (Undesignate.ref u); _ -> Nothing)
            (doing "are no longer suspected" "is no longer suspected"),
          Grammar.embed Effect.Explore (\e -> case e of Effect.Explore r -> Just r; _ -> Nothing) explores,
          Grammar.embed
            (\(r, n) -> Effect.Connive Connive.MkConnive {Connive.quantity = n, Connive.ref = r})
            (\e -> case e of Effect.Connive c -> Just (Connive.ref c, Connive.quantity c); _ -> Nothing)
            (Grammar.both (doing "connive" "connives") connived),
          Reference.foretold ["excess damage"] "excess" (\e -> case e of Effect.Fight f -> Fight.excessTally f; _ -> Nothing) (\slot e -> case e of Effect.Fight f -> Effect.Fight f {Fight.excessTally = slot}; _ -> e) (\slot _ s -> s {Scope.excess = Just slot}) $
            Grammar.embed
              (\((first, hop), second) -> Effect.Fight Fight.MkFight {Fight.first = first, Fight.second = second, Fight.hop = hop, Fight.excessTally = Nothing, Fight.paired = False})
              (\e -> case e of Effect.Fight f -> Just ((Fight.first f, Fight.hop f), Fight.second f); _ -> Nothing)
              -- Nothing is told to fight itself.
              (Grammar.admitting (const (\((first, _), second) -> first /= second)) (Grammar.both (Grammar.after fighter (verb Oracle.Filter.Singular "fight" "fights" <> " ")) (Grammar.choice [Reference.targetPermanent Oracle.Filter.Singular, Reference.that]))),
          pairing
        ]

-- | "Target creature phases out. It can't phase in for as long as you control ~"
-- (CR 702.26b). The prohibition is first, a permanent already phased out being
-- none it finds.
kept :: Mood.Mood -> Grammar [Effect]
kept mood =
  let barred ref d = Effect.Prohibit Prohibit.MkProhibit {Prohibit.what = Prohibition.Phase PhaseDirection.In, Prohibit.duration = d, Prohibit.affected = RestrictedCreatures.Named ref}
      match es = case es of
        [Effect.Prohibit p, Effect.PhaseOut o] -> Just (PhaseOut.ref o, Prohibit.duration p)
        _ -> Nothing
      isOne r = case r of
        ObjectRef.InSlot _ -> True
        _ -> False
      held one pronoun_ = Grammar.both (Grammar.admitting (const ((== one) . isOne)) (phased mood)) . Grammar.before ". " $ Grammar.choice [Grammar.before (pronoun_ <> " can't phase in") Time.trailing, Grammar.after Time.leading (pronoun_ <> " can't phase in")]
   in Grammar.mentioning " can't phase in" . Grammar.embed (\(r, d) -> [barred r d, vanishing r]) match $
        Grammar.choice [held True "it", held False "they"]

vanishing :: ObjectRef.ObjectRef -> Effect
vanishing ref = Effect.PhaseOut PhaseOut.MkPhaseOut {PhaseOut.ref = ref, PhaseOut.duration = Nothing, PhaseOut.slot = Nothing, PhaseOut.phasesIn = Nothing, PhaseOut.phasingIn = Nothing}

-- | What is said to phase out (CR 702.26b), of the source and another together too.
phased :: Mood.Mood -> Grammar ObjectRef.ObjectRef
phased mood =
  let both_ =
        Grammar.partial
          (\(a, b) -> Just (ObjectRef.AllOf (ObjectRef.InSlot a :| [b])))
          (\r -> case r of ObjectRef.AllOf (ObjectRef.InSlot a :| [b]) -> Just (a, b); _ -> Nothing)
          (Grammar.both (Grammar.after (Reference.again Reference.source (Reference.pronoun "it")) " and ") (Grammar.choice [Reference.inSlot (Grammar.choice [Reference.that, Reference.targetPermanent Oracle.Filter.Singular]), Reference.jointly]))
   in Grammar.choice [Grammar.after (Reference.subject Oracle.Filter.Singular) (if mood == Mood.Had then " phase out" else " phases out"), Grammar.after (Reference.subject Oracle.Filter.Plural) " phase out", Grammar.after both_ " phase out"]

-- | "Those creatures fight each other", of two targets chosen together (CR
-- 701.14a).
pairing :: Grammar Effect
pairing =
  let both s = case fmap snd (Scope.worded s) of
        [a, b] -> fighting a b ["those creatures fight each other", "the chosen creatures fight each other"]
        _ | Scope.plural s, [slot] <- Scope.antecedent s, Foldable.all (isTwo . TargetSlot.count) (Map.lookup slot (Scope.slots s)) -> fighting slot slot ["those creatures fight each other"]
        _ -> Grammar.choice []
      fighting a b = Grammar.choice . fmap (\w -> Grammar.exactly w (Effect.Fight Fight.MkFight {Fight.first = a, Fight.second = b, Fight.hop = Hop.Itself, Fight.excessTally = Nothing, Fight.paired = False}))
      -- One slot's two targets are told apart by nothing (CR 701.14b).
      isTwo n = case n of
        SlotCount.Printed c -> TargetCount.least c == 2 && TargetCount.most c == Just 2
        _ -> False
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["those creatures ", "the chosen creatures "], Grammar.parse = \s t -> Grammar.parse (both s) s t, Grammar.render = \s e -> Grammar.render (both s) s e}

-- | One action done over, each time an instruction of its own (CR 608.2c):
-- "investigate twice".
repeated :: Grammar [Effect]
repeated = Grammar.choice [counted, Grammar.only differing]

-- | "Proliferate a number of times equal to the difference", after an "if" that one
-- number is less than another.
differing :: Grammar Effect
differing =
  let make q = Effect.ForEachNumber ForEachNumber.MkForEachNumber {ForEachNumber.upTo = q, ForEachNumber.slot = SlotName.MkSlotName (Text.pack "number"), ForEachNumber.body = Seq.singleton (Effect.Proliferate Nothing), ForEachNumber.payGate = Nothing, ForEachNumber.individually = True}
      named s = Grammar.choice (foldMap (\q -> [Grammar.exactly "proliferate a number of times equal to the difference" (make q)]) (Scope.difference s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["proliferate a number"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s e -> Grammar.render (named s) s e}

counted :: Grammar [Effect]
counted =
  let verbs = Grammar.choice [Grammar.exactly "investigate" (Minting.investigated Reference.you), Grammar.exactly "proliferate" (Effect.Proliferate Nothing), Grammar.exactly "populate" (Effect.Populate Nothing)]
   in Grammar.partial
        (\(e, n) -> Just (List.genericReplicate n e))
        (\es -> case es of e : _ | Foldable.all (== e) es -> Just (e, List.genericLength es); _ -> Nothing)
        (Grammar.both (Grammar.after verbs " ") Number.times)

-- | "Assemble two Contraptions" (the Unstable FAQ).
assembled :: Grammar [Effect]
assembled = assembling (Grammar.exactly "assemble " Nothing)

-- | "It assembles a Contraption", by a permanent (the Unstable FAQ).
rigged :: Grammar [Effect]
rigged = assembling (Grammar.partial (Just . Just) id (Grammar.after (Reference.subject Oracle.Filter.Singular) " assembles "))

-- | Contraptions assembled by the player or permanent given, one at a time (the
-- Unstable FAQ): "a Contraption", "X Contraptions", "a number of Contraptions
-- equal to the result", "a Contraption for each Contraption you control".
assembling :: Grammar (Maybe ObjectRef.ObjectRef) -> Grammar [Effect]
assembling assembler =
  let one = Effect.Assemble
      make (ref, q) = case q of
        Quantity.Literal n -> List.genericReplicate n (one ref)
        _ -> [Effect.ForEachNumber ForEachNumber.MkForEachNumber {ForEachNumber.upTo = q, ForEachNumber.slot = SlotName.MkSlotName (Text.pack "number"), ForEachNumber.body = Seq.singleton (one ref), ForEachNumber.payGate = Nothing, ForEachNumber.individually = True}]
      match es = case es of
        [Effect.ForEachNumber n] | [Effect.Assemble ref] <- Foldable.toList (ForEachNumber.body n) -> Just (ref, ForEachNumber.upTo n)
        Effect.Assemble ref : _ | Foldable.all (== one ref) es -> Just (ref, Quantity.Literal (List.genericLength es))
        _ -> Nothing
      single = Grammar.exactly "a Contraption" (Quantity.Literal 1)
      whole = Grammar.partial (Just . fst) (\q -> Just (q, ()))
      several =
        Grammar.choice
          [ single,
            Grammar.after (Grammar.choice [Number.manifold, Number.stepped Number.x]) " Contraptions",
            Grammar.before "a number of Contraptions equal to " Count.amount,
            whole (Count.perEach (Grammar.both single (Grammar.exactly "" ())))
          ]
   in Grammar.mentioning " Contraption" (Grammar.embed make match (Grammar.both assembler several))
