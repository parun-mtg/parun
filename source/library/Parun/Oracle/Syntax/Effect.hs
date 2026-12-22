{-# LANGUAGE Safe #-}

-- Instructions (CR 608.2c) as sentences: "Destroy target creature", "you gain 3
-- life", "target creature gets +2/+2 and gains trample until end of turn".
module Parun.Oracle.Syntax.Effect where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | A list of one.
only :: (Eq a) => Grammar a -> Grammar [a]
only = Grammar.embed pure (\as -> case as of [a] -> Just a; _ -> Nothing)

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
  let commands = [only (Grammar.choice [move, status, stack, counters]), mana]
      statements = [only (damage mood), change mood, players mood]
   in Grammar.choice $ case mood of
        Stated -> only prohibited : statements <> commands
        Offered -> commands <> [performed Second Reference.you]
        Had -> statements

-- | "~ deals 2 damage to any target", "it deals 1 damage to each creature and
-- each player" (CR 120).
damage :: Mood -> Grammar Effect
damage mood =
  let verb = if mood == Had then " deal " else " deals "
      make (n, refs) =
        Effect.DealDamage
          DealDamage.MkDealDamage
            { DealDamage.parts = Seq.fromList (fmap (\r -> DamagePart.MkDamagePart r n) refs),
              DealDamage.dealer = Nothing,
              DealDamage.dealers = Nothing,
              DealDamage.excess = Nothing,
              DealDamage.tally = Nothing,
              DealDamage.damaged = Nothing,
              DealDamage.excessTally = Nothing,
              DealDamage.unpreventable = False
            }
      match e = case e of
        Effect.DealDamage d
          | parts@(p : _) <- Foldable.toList (DealDamage.parts d) -> Just (DamagePart.quantity p, fmap DamagePart.ref parts)
        _ -> Nothing
      -- The source is what deals it, by name or as "it".
      from g = Grammar.partial (\(slot, n) -> if slot == Target.selfSlot then Just n else Nothing) (\n -> Just (Target.selfSlot, n)) (Grammar.both g (Grammar.before verb Number.amount))
      -- "It" stays what it was: "~ deals 2 damage to it".
      named = Grammar.exactly Reference.self Target.selfSlot
      whole g = Grammar.embed make match (joined (from g))
      joined g =
        Grammar.choice
          [ Grammar.both (Grammar.after g " damage to ") (Grammar.separated (Grammar.word " and ") Reference.damaged),
            repeated g
          ]
   in Grammar.choice [whole named, whole (Reference.pronoun "it")]

-- | "3 damage to any target and 3 damage to you", for parts of the same amount.
repeated :: Grammar Quantity.Quantity -> Grammar (Quantity.Quantity, [ObjectRef.ObjectRef])
repeated g =
  Grammar.partial
    (\(((n, a), m), b) -> Monad.guard (n == m) *> Just (n, [a, b]))
    (\(n, refs) -> case refs of [a, b] -> Just (((n, a), n), b); _ -> Nothing)
    (Grammar.both (Grammar.both (Grammar.both (Grammar.after g " damage to ") Reference.damaged) (Grammar.before " and " Number.amount)) (Grammar.before " damage to " Reference.damaged))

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
        MoveToZone.shuffled = False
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
      one = Reference.inSlot (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.targetPermanent Oracle.Filter.Singular])
      many = Grammar.choice [Reference.inSlot (Reference.targetPermanent Oracle.Filter.Plural), Reference.every "all " Oracle.Filter.Plural]
   in Grammar.choice
        [ destroy Regenerability.Regenerable (Grammar.before "destroy " Reference.objects),
          destroy Regenerability.CantBeRegenerated (unregenerated Reference.object ["it", "that creature"]),
          destroy Regenerability.CantBeRegenerated (unregenerated (Grammar.choice [Reference.every "all " Oracle.Filter.Plural, Reference.every "each " Oracle.Filter.Singular]) ["they", "those creatures"]),
          put Zone.Exile (Grammar.before "exile " (Grammar.choice [Reference.objects, anyones])),
          put Zone.Hand (between "return " (Grammar.choice [one, Reference.host]) " to its owner's hand"),
          put Zone.Hand (between "return " many " to their owners' hands"),
          put Zone.Hand (between "return " yours " to your hand"),
          put Zone.Hand (between "return " pair " from your graveyard to your hand"),
          to Zone.Hand (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "return " buried " from your graveyard to your hand"),
          -- The card becomes a new object (CR 400.7), which "it" would then be.
          put Zone.Battlefield (between "return " (Reference.forgetting yours) " to the battlefield"),
          at LibraryPosition.Top (between "put " one " on top of its owner's library"),
          at LibraryPosition.Top (between "put " yours " on top of your library"),
          at LibraryPosition.Bottom (between "put " one " on the bottom of its owner's library"),
          at LibraryPosition.Bottom (between "put " yours " on the bottom of your library"),
          sacrifice (Grammar.before "sacrifice " named),
          Grammar.exactly ("exile " <> Reference.self) Effect.ExileThisSpell
        ]

-- | What changes a permanent's status or face (CR 110.5, CR 701.27).
status :: Grammar Effect
status =
  Grammar.choice
    [ Grammar.embed (Effect.Tap . Tap.plain) (\e -> case e of Effect.Tap t -> Just (Tap.ref t); _ -> Nothing) (Grammar.before "tap " Reference.objects),
      Grammar.embed Effect.Untap (\e -> case e of Effect.Untap r -> Just r; _ -> Nothing) (Grammar.before "untap " Reference.objects),
      Grammar.embed Effect.Transform (\e -> case e of Effect.Transform r -> Just r; _ -> Nothing) (Grammar.before "transform " (Reference.inSlot (Grammar.choice [Reference.source, Reference.pronoun "it"]))),
      Grammar.embed (regenerate . matching) regenerated (Grammar.before "regenerate " (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.targetPermanent Oracle.Filter.Singular]))
    ]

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

-- | "Put two +1/+1 counters on target creature" (CR 122), or a placement on
-- each of two objects, one instruction all the same (CR 608.2f): "put a +1/+1
-- counter on that creature and a +1/+1 counter on this creature".
counters :: Grammar Effect
counters =
  let putting (part, also) =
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
      parts e = case e of
        Effect.PutCounters p | part NonEmpty.:| also <- PutCounters.parts p -> Just (part, also)
        _ -> Nothing
      alone :: Grammar (PutCountersPart.PutCountersPart, [PutCountersPart.PutCountersPart])
      alone = Grammar.embed (\part -> (part, [])) (Just . fst) placed
      paired :: Grammar (PutCountersPart.PutCountersPart, [PutCountersPart.PutCountersPart])
      paired = Grammar.embed (fmap pure) (traverse Maybe.listToMaybe) (Grammar.both placed (Grammar.before " and " placed))
   in Grammar.embed putting parts (Grammar.before "put " (Grammar.choice [alone, paired]))

-- | "A +1/+1 counter on it".
placed :: Grammar PutCountersPart.PutCountersPart
placed =
  let kinded kind =
        let counterWord = Foldable.concatMap Text.unpack (take 1 (Cost.counterWord (const []) kind))
         in Grammar.embed
              (uncurry (PutCountersPart.MkPutCountersPart kind []))
              (\part -> Just (PutCountersPart.quantity part, PutCountersPart.ref part))
              ( Grammar.both
                  (Grammar.after (Number.counted (counterWord <> " counter") (counterWord <> " counters")) " on ")
                  Reference.bearer
              )
   in Grammar.choice (fmap kinded Syntax.Cost.counterKinds)

-- | "Counter target spell" (CR 701.6).
stack :: Grammar Effect
stack =
  Grammar.embed
    (\r -> Effect.Counter Counter.MkCounter {Counter.ref = r, Counter.slot = Nothing, Counter.sources = Nothing, Counter.instead = Nothing})
    (\e -> case e of Effect.Counter c -> Just (Counter.ref c); _ -> Nothing)
    (Grammar.before "counter " (Reference.inSlot Reference.targetSpell))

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

-- | A change to what permanents are until end of turn (CR 611.2): power and
-- toughness first, then keywords.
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
          (\(p, t) -> Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t))
          (\m -> case m of Modification.ModifyPowerToughness c -> Just (ModifyPowerToughness.power c, ModifyPowerToughness.toughness c); _ -> Nothing)
          Number.change
      gained :: Grammar (Modification.Modification Ability)
      gained = Grammar.embed Modification.GainKeyword (\m -> case m of Modification.GainKeyword k -> Just k; _ -> Nothing) Noun.keyword
      verbs number =
        let (gets, gains) = case number of
              Oracle.Filter.Singular | mood /= Had -> (" gets ", " gains ")
              _ -> (" get ", " gain ")
            grown = Grammar.before gets resized
            keywords = Grammar.before gains (Grammar.listed "and" gained)
         in Grammar.choice
              [ only grown,
                Grammar.embed (uncurry (:)) uncons (Grammar.both grown (Grammar.before " and" keywords)),
                keywords
              ]
      uncons as = case as of
        a : rest -> Just (a, rest)
        [] -> Nothing
      said number = Grammar.after (Grammar.both (Reference.subject number) (verbs number)) " until end of turn"
   in Grammar.embed make match (Grammar.choice [said Oracle.Filter.Singular, said Oracle.Filter.Plural])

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
      counted production suffix =
        Grammar.embed
          (\n -> add n production)
          (\e -> case e of Effect.AddMana a -> Just (ManaAddition.count a); _ -> Nothing)
          (Grammar.after (Grammar.choice [Number.literal Number.several, Number.x]) suffix)
   in Grammar.before
        "add "
        ( Grammar.choice
            [ Grammar.separated (Grammar.word "") typed,
              only (Grammar.exactly "one mana of any color" (add (Quantity.Literal 1) (ManaProduction.AnyColor ColorSpread.OneColor))),
              only (counted (ManaProduction.AnyColor ColorSpread.OneColor) " mana of any one color"),
              only (counted (ManaProduction.AnyColor ColorSpread.AnyCombination) " mana in any combination of colors")
            ]
        )

-- | A verb form: an instruction to you, or a statement about someone.
data Person
  = Imperative
  | Second
  | Third
  | -- | "You may have target player draw".
    Bare
  deriving (Bounded, Enum, Eq, Show)

-- | What a player does: draws, discards, mills, scries, surveils, or gains or
-- loses life (CR 121, 701.9, 701.17, 701.22, 701.25, 119).
action :: Person -> PlayerRef.PlayerRef -> Grammar Effect
action person who =
  let verb base third = case person of
        Third -> third <> " "
        _ -> base <> " "
      cards = Number.counted "card" "cards"
      -- A draw step's own draw is what another adds to (CR 504.1).
      drawn = Grammar.choice [cards, Grammar.heard (Number.counted "additional card" "additional cards")]
      life = Grammar.after Number.amount " life"
      pair = PlayerQuantity.MkPlayerQuantity who
      draws, discards, mills, scries, surveils, gains, loses :: Grammar Effect
      draws = Grammar.embed (\n -> Effect.Draw Draw.MkDraw {Draw.player = who, Draw.quantity = n, Draw.slot = Nothing, Draw.drawers = Nothing}) (\e -> case e of Effect.Draw d -> Just (Draw.quantity d); _ -> Nothing) (Grammar.before (verb "draw" "draws") drawn)
      discards = Grammar.embed (\n -> Effect.Discard (Discard.Counted CountedDiscard.MkCountedDiscard {CountedDiscard.player = who, CountedDiscard.quantity = n, CountedDiscard.discarded = Nothing})) (\e -> case e of Effect.Discard (Discard.Counted d) -> Just (CountedDiscard.quantity d); _ -> Nothing) (Grammar.before (verb "discard" "discards") cards)
      mills = Grammar.embed (\n -> Effect.Mill Mill.MkMill {Mill.player = who, Mill.quantity = n, Mill.tally = Nothing, Mill.slot = Nothing}) (\e -> case e of Effect.Mill m -> Just (Mill.quantity m); _ -> Nothing) (Grammar.before (verb "mill" "mills") cards)
      scries = Grammar.embed (Effect.Scry . pair) (\e -> case e of Effect.Scry q -> Just (PlayerQuantity.quantity q); _ -> Nothing) (Grammar.before (verb "scry" "scries") Number.amount)
      surveils = Grammar.embed (\n -> Effect.Surveil Surveil.MkSurveil {Surveil.player = who, Surveil.quantity = n, Surveil.slot = Nothing}) (\e -> case e of Effect.Surveil v -> Just (Surveil.quantity v); _ -> Nothing) (Grammar.before (verb "surveil" "surveils") Number.amount)
      gains = Grammar.embed (Effect.GainLife . pair) (\e -> case e of Effect.GainLife q -> Just (PlayerQuantity.quantity q); _ -> Nothing) (Grammar.before (verb "gain" "gains") life)
      loses = Grammar.embed (\n -> Effect.LoseLife LifeLoss.MkLifeLoss {LifeLoss.player = who, LifeLoss.quantity = n, LifeLoss.cause = LifeLossCause.ByEffect, LifeLoss.tally = Nothing}) (\e -> case e of Effect.LoseLife l -> Just (LifeLoss.quantity l); _ -> Nothing) (Grammar.before (verb "lose" "loses") life)
   in Grammar.choice $ case person of
        -- "Gain 3 life" is no instruction Oracle text gives; "you gain" is.
        Imperative -> [draws, discards, mills, scries, surveils]
        _ -> [gains, loses, draws, discards, mills, scries, surveils]

-- | What one player does, one thing or several.
players :: Mood -> Grammar [Effect]
players mood =
  let person = if mood == Had then Bare else Third
      -- The player is read first and says who the rest is about.
      about =
        Grammar.MkGrammar
          { Grammar.parse = \s t -> do
              (who, s1, t1) <- Grammar.parse (Grammar.after Reference.player " ") s t
              Grammar.parse (performed person who) s1 t1,
            Grammar.render = \s es -> do
              who <- foldMap actor (take 1 es)
              (t1, s1) <- Grammar.render (Grammar.after Reference.player " ") s who
              (t2, s2) <- Grammar.render (performed person who) s1 es
              pure (t1 <> t2, s2)
          }
   in Grammar.choice
        ( (if mood == Stated then [performed Imperative Reference.you, Grammar.before "you " (performed Second Reference.you)] else [])
            <> [about]
        )

-- | One thing a player does, or several run together: "mill two cards, draw two
-- cards, then discard two cards".
performed :: Person -> PlayerRef.PlayerRef -> Grammar [Effect]
performed person who =
  let g = action person who
      longer :: [Effect] -> Maybe [Effect]
      longer = Monad.mfilter ((> 1) . Foldable.length) . Just
   in Grammar.choice
        [ only g,
          Grammar.partial longer longer (Grammar.listed "and" g),
          Grammar.partial longer longer (Grammar.listed ", then" g)
        ]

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
      Clause.effects = Seq.fromList es
    }

-- | A cost you may pay as this resolves (CR 118.12).
gate :: Cost.Type.Cost Keyword.Keyword -> PayGate.PayGate
gate cost =
  PayGate.MkPayGate
    { PayGate.payer = PlayerRef.InSlot Target.youSlot,
      PayGate.grouping = PayerGrouping.Severally,
      PayGate.cost = CostChoice.MkCostChoice (NonEmpty.singleton cost),
      PayGate.basis = Nothing,
      PayGate.branch = PayBranch.IfPaid Nothing,
      PayGate.obligation = PayObligation.Optional,
      PayGate.perEach = Nothing,
      -- An X no announcement gave is the payer's to choose (CR 107.3f).
      PayGate.x = Monad.guard (Foldable.elem ManaSymbol.Variable (foldMap ManaCost.unwrap (Cost.Type.mana cost))) *> Just (GateX.Chosen Target.xSlot Nothing),
      PayGate.offeredAt = Nothing,
      PayGate.marks = Map.empty
    }

-- | A mode's clauses without the period closing them (CR 608.2c).
clauses :: Grammar [Clause.Clause Card.Card Ability]
clauses =
  let may = Optionality.Optional Reference.you MayPass.AllSeatsFirst
      effects = Foldable.toList . Clause.effects
      sentences = Grammar.chunked (Grammar.choice (fmap Grammar.word [". ", ", then ", " and ", ". then "])) (instruction Stated)
      -- "You may" governs what is joined to it, not the next sentence.
      offered = Grammar.chunked (Grammar.choice (fmap Grammar.word [" and ", ", then "]))
      plain = Grammar.embed (clause Optionality.Mandatory Nothing) (Just . effects) sentences
      optional = Grammar.embed (clause may Nothing) (Just . effects) (Grammar.choice [Grammar.before "you may " (offered (instruction Offered)), Grammar.before "you may have " (offered (instruction Had))])
      following = Grammar.embed (clause Optionality.Mandatory (Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex 0 :| [])))) (Just . effects) (Grammar.before ". if you do, " sentences)
      -- What you may do and then act on having done is a cost (CR 118.12), which
      -- the pool writes either way.
      gated =
        Grammar.embed
          (\(c, es) -> (clause Optionality.Mandatory Nothing es) {Clause.payGate = Just (gate c)})
          (\c -> fmap (\g -> (NonEmpty.head (CostChoice.unwrap (PayGate.cost g)), effects c)) (Clause.payGate c))
          (Grammar.both (Grammar.before "you may " Syntax.Cost.resolving) (Grammar.before ". if you do, " sentences))
      two g h = Grammar.partial (\(a, b) -> Just [a, b]) (\cs -> case cs of [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both g h)
   in Grammar.choice
        [ only plain,
          only optional,
          two optional following,
          only gated,
          two (Grammar.after optional ". ") plain,
          two (Grammar.after plain ". ") optional
        ]

-- | A payload of one mode (CR 700.2), whose target slots are the ones its words
-- announce, from first word to the period ending it.
modal :: Grammar (Modal.Modal Card.Card Ability)
modal =
  let g = Grammar.after clauses "."
      make slots cs =
        Modal.MkModal
          { Modal.modes = Seq.singleton Mode.MkMode {Mode.clauses = Seq.fromList cs, Mode.targetSlots = slots},
            Modal.selection = ModeSelection.ChooseExactly 1,
            Modal.memory = ModeMemory.NoMemory,
            Modal.shared = Seq.empty
          }
   in Grammar.MkGrammar
        { Grammar.parse = \s t -> fmap (\(cs, after, rest) -> (make (Scope.slots after) cs, after, rest)) (Grammar.parse g s t),
          Grammar.render = \s m -> do
            [mode] <- [Foldable.toList (Modal.modes m)]
            let cs = Foldable.toList (Mode.clauses mode)
            Monad.guard (m == make (Mode.targetSlots mode) cs)
            (t, after) <- Grammar.render g s {Scope.slots = Mode.targetSlots mode} cs
            -- A slot the words never announced would be lost.
            Monad.guard (Map.null (Scope.slots after))
            pure (t, after)
        }
